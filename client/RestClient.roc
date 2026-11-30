import core.Link
import core.Model
import core.Wire
import http.Request
import http.Response
import pf.Http
import pf.Url
import transport.HttpSupport

RestClient :: [].{
	Config : { entry_point : Str, credentials : Str -> Str, timeout_ms : U64 }
	State : { entry_point : Str, rel : Str, media_type : Str, links : List(Link.Value), body : List(U8), status : U16 }
	Session : { base : Url.Url, api : Model.Api, root : State, token : Str, config : Config }
	Selection : { rel : Str, method : Model.Method, input : Str, output : Str }
	Error : [
		InvalidEntryPoint(Str),
		InvalidLinkTarget(Str),
		CrossOriginLink(Str),
		TransportError(Str),
		HttpError({ status : U16, body : List(U8) }),
		InvalidApi(Wire.Error),
		InvalidLinks(Str),
		InvalidPayload(Str),
		UnknownMediaType(Str),
		WrongEntryPoint,
		LinkNotFound(Str),
		AmbiguousLink(Str),
	]

	config : Str -> Config
	config = |entry_point| { entry_point, credentials: |_| "", timeout_ms: Http.default_timeout_ms }

	connect! : Config => Try(Session, Error)
	connect! = |settings| {
		base = entry_url(settings.entry_point)?
		request = make_request(base, Get, [], "", "*/*", settings.timeout_ms)
		{ response, token } = send!(request, "", settings.credentials)?
		source = Str.from_utf8(response.body()) ? |_| InvalidApi(InvalidJson(0))
		api = Wire.from_json(source) ? InvalidApi
		root = make_state(base, api, "", response)?
		Ok({ base, api, root, token, config: settings })
	}

	head! : Session, State, Str => Try({ session : Session, state : State }, Error)
	head! = |session, state, rel| follow!(session, state, { rel, method: Head, input: "", output: "" }, [])

	get! : Session, State, Str => Try({ session : Session, state : State }, Error)
	get! = |session, state, rel| follow!(session, state, { rel, method: Get, input: "", output: "" }, [])

	delete! : Session, State, Str => Try({ session : Session, state : State }, Error)
	delete! = |session, state, rel| follow!(session, state, { rel, method: Delete, input: "", output: "" }, [])

	put! : Session, State, Str, Str, value => Try({ session : Session, state : State }, Error) where [value.encoder_for : _]
	put! = |session, state, rel, input, value| {
		body = Json.to_str_try(value) ? |err| InvalidPayload(Str.inspect(err))
		follow!(session, state, { rel, method: Put, input, output: "" }, body.to_utf8())
	}

	data : State -> Try(value, [InvalidJson(Str)]) where [value.parser_for : _]
	data = |state| {
		source = Str.from_utf8(state.body) ? |_| Json.invalid_json({})
		Json.parse(source)
	}

	follow! : Session, State, Selection, List(U8) => Try({ session : Session, state : State }, Error)
	follow! = |session, state, selection, body| {
		if state.entry_point != session.base.to_str() {
			return Err(WrongEntryPoint)
		}
		selected = select(state.links, selection)?
		target = target_url(session.base, selected.path)?
		request = make_request(target, selection.method, body, selected.link.input, selected.link.output, session.config.timeout_ms)
		{ response, token } = send!(request, session.token, session.config.credentials)?
		next = make_state(session.base, session.api, selected.link.rel, response)?
		Ok({ session: { ..session, token }, state: next })
	}

	select : List(Link.Value), Selection -> Try(Link.Value, Error)
	select = |links, { rel, method, input, output }| {
		matches = links.keep_if(
			|item|
				item.link.rel.caseless_ascii_equals(rel)
					and (method == Head or (item.link.method == method and item.link.input == input))
					and (output == "" or item.link.output == output)
					and (method != Head or input == "" or item.link.input == input),
		)
		match matches {
			[one] => Ok(one)
			[] => Err(LinkNotFound(rel))
			_ => Err(AmbiguousLink(rel))
		}
	}

	entry_url : Str -> Try(Url.Url, Error)
	entry_url = |base| {
		url = Url.parse(base) ? |_| InvalidEntryPoint(base)
		if url.query() != None or url.fragment() != None {
			return Err(InvalidEntryPoint(base))
		}
		if url.path().ends_with("/") {
			Ok(url)
		} else {
			normalized = Url.parse("${url.to_str()}/") ? |_| InvalidEntryPoint(base)
			Ok(normalized)
		}
	}

	target_url : Url.Url, Str -> Try(Url.Url, Error)
	target_url = |base, path| {
		if path.starts_with("//") or path == "" {
			return Err(InvalidLinkTarget(path))
		}
		reference = if path.starts_with("/") {
			{ after, .. } = path.split_first("/") ? |_| InvalidLinkTarget(path)
			"./${after}"
		} else {
			path
		}
		target = base.resolve(reference) ? |_| InvalidLinkTarget(path)
		if target.scheme() != base.scheme() or target.host() != base.host() or target.port() != base.port() {
			return Err(CrossOriginLink(path))
		}
		Ok(target)
	}

	make_request : Url.Url, Model.Method, List(U8), Str, Str, U64 -> Request.Request
	make_request = |url, method, body, input, output, timeout_ms| {
		request = Request.from_method(HttpSupport.method(method))
			.with_uri(url.to_str()).with_body(body).with_timeout(TimeoutMilliseconds(timeout_ms))
			.add_header("Accept", output)
		if input == "" {
			request
		} else {
			request.add_header("Content-Type", input)
		}
	}

	send! : Request.Request, Str, (Str -> Str) => Try({ response : Response.Response, token : Str }, Error)
	send! = |request, token, credentials| {
		initial = send_once!(request, token)?
		challenge = HttpSupport.header(initial.headers(), "WWW-Authenticate")
		retry_token = if initial.status() == 401 and challenge != "" {
			credentials(challenge)
		} else {
			""
		}
		(response, sent_token) = if retry_token == "" {
			(initial, token)
		} else {
			(send_once!(request, retry_token)?, retry_token)
		}
		if response.status() < 200 or response.status() >= 300 {
			return Err(HttpError({ status: response.status(), body: response.body() }))
		}
		next_token = HttpSupport.header(response.headers(), "Authorization")
		Ok({
			response,
			token: if next_token == "" {
				sent_token
			} else {
				next_token
			},
		})
	}

	send_once! : Request.Request, Str => Try(Response.Response, Error)
	send_once! = |request, token| {
		with_auth = if token == "" {
			request
		} else {
			request.add_header("Authorization", token)
		}
		Http.send!(with_auth).map_err(|err| TransportError(Str.inspect(err)))
	}

	make_state : Url.Url, Model.Api, Str, Response.Response -> Try(State, Error)
	make_state = |base, api, rel, response| {
		headers = response.headers()
		media_type = HttpSupport.media_type(HttpSupport.header(headers, "Content-Type"))
		_ = Model.media_type(api, media_type)?
		link_fields = headers.keep_if(|entry| entry.name.caseless_ascii_equals("Link") and entry.value.trim() != "")
		wire_links = Str.join_with(link_fields.map(|entry| entry.value), ", ")
		links = Link.from_header(wire_links) ? |err| InvalidLinks(Str.inspect(err))
		known = links.keep_if(|item| Model.permits(api, Media(media_type), item.link))
		Ok({ entry_point: base.to_str(), rel, media_type, links: known, body: response.body(), status: response.status() })
	}
}

expect {
	base = RestClient.entry_url("https://example.com/mount") ?? crash "invalid test base"
	match RestClient.target_url(base, "/auth/account?accountNumber=42") {
		Ok(url) => url.to_str() == "https://example.com/mount/auth/account?accountNumber=42"
		Err(_) => False
	}
}

expect {
	base = RestClient.entry_url("https://example.com/mount") ?? crash "invalid test base"
	match RestClient.target_url(base, "https://example.com:8443/auth") {
		Err(CrossOriginLink(_)) => True
		_ => False
	}
}

expect {
	links = [
		{ path: "/account", link: { rel: "changeName", method: Put, input: "application/Name+json", output: "application/Account+json" } },
		{ path: "/account", link: { rel: "changeName", method: Put, input: "application/ChangeName+json", output: "application/Account+json" } },
	]
	selection = { rel: "CHANGENAME", method: Put, input: "application/Name+json", output: "application/Account+json" }
	RestClient.select(links, selection) == links.get(0).map_err(|_| LinkNotFound(selection.rel))
		and RestClient.select(links, { ..selection, method: Head, input: "" }) == Err(AmbiguousLink(selection.rel))
}

expect {
	entry = { name: "demo", context: Media(Model.api_media_type), link: { rel: "demo", method: Get, input: "", output: Model.api_media_type } }
	api = { types: [Model.api_type], transitions: [Model.api_transition, entry] }
	base = RestClient.entry_url("https://example.com") ?? crash "invalid test base"
	response = Response.from_status(200)
		.add_header("CONTENT-TYPE", "application/RestAPI+json; charset=utf-8")
		.add_header("Link", Link.to_header({ path: "/demo", link: entry.link }))
		.add_header("link", Link.to_header({ path: "/other", link: { ..entry.link, rel: "other" } }))
	match RestClient.make_state(base, api, "", response) {
		Ok(state) => state.links == [{ path: "/demo", link: entry.link }]
		Err(_) => False
	}
}
