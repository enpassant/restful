import core.Link
import core.Model
import core.Wire
import http.Request
import http.Response
import transport.HttpSupport

RestClient :: [].{
	Config : { entry_point : Str, credentials : Str -> Str, timeout_ms : U64 }
	State : { entry_point : Str, rel : Str, media_type : Str, links : List(Link.Value), body : List(U8), status : U16 }
	UrlParts : { scheme : [Http, Https], host : Str, port : [None, Some(U16)], path : Str, has_query : Bool, has_fragment : Bool }
	UrlOps(url) : {
		parse : Str -> Try(url, [InvalidUrl]),
		resolve : url, Str -> Try(url, [InvalidUrl]),
		format : url -> Str,
		parts : url -> UrlParts,
	}
	Primitives(url) : { send! : Request.Request => Try(Response.Response, [TransportError(Str)]), urls : UrlOps(url) }
	Session(url) : { base : url, api : Model.Api, root : State, token : Str, config : Config, primitives : Primitives(url) }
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
	config = |entry_point| { entry_point, credentials: |_| "", timeout_ms: 30_000 }

	connect! : Config, Primitives(url) => Try(Session(url), Error)
	connect! = |settings, primitives| {
		base = entry_url(primitives.urls, settings.entry_point)?
		entry_point = (primitives.urls.format)(base)
		request = make_request(entry_point, Get, [], "", "*/*", settings.timeout_ms)
		{ response, token } = send!(primitives.send!, request, "", settings.credentials)?
		source = Str.from_utf8(response.body()) ? |_| InvalidApi(InvalidJson(0))
		api = Wire.from_json(source) ? InvalidApi
		root = make_state(entry_point, api, "", response)?
		Ok({ base, api, root, token, config: settings, primitives })
	}

	head! : Session(url), State, Str => Try({ session : Session(url), state : State }, Error)
	head! = |session, state, rel| follow!(session, state, { rel, method: Head, input: "", output: "" }, [])

	get! : Session(url), State, Str => Try({ session : Session(url), state : State }, Error)
	get! = |session, state, rel| follow!(session, state, { rel, method: Get, input: "", output: "" }, [])

	delete! : Session(url), State, Str => Try({ session : Session(url), state : State }, Error)
	delete! = |session, state, rel| follow!(session, state, { rel, method: Delete, input: "", output: "" }, [])

	put! : Session(url), State, Str, Str, value => Try({ session : Session(url), state : State }, Error) where [value.encoder_for : _]
	put! = |session, state, rel, input, value| {
		body = Json.to_str_try(value) ? |err| InvalidPayload(Str.inspect(err))
		follow!(session, state, { rel, method: Put, input, output: "" }, body.to_utf8())
	}

	data : State -> Try(value, [InvalidJson(Str)]) where [value.parser_for : _]
	data = |state| {
		source = Str.from_utf8(state.body) ? |_| Json.invalid_json({})
		Json.parse(source)
	}

	follow! : Session(url), State, Selection, List(U8) => Try({ session : Session(url), state : State }, Error)
	follow! = |session, state, selection, body| {
		urls = session.primitives.urls
		entry_point = (urls.format)(session.base)
		if state.entry_point != entry_point {
			return Err(WrongEntryPoint)
		}
		selected = select(state.links, selection)?
		target = target_url(urls, session.base, selected.path)?
		request = make_request((urls.format)(target), selection.method, body, selected.link.input, selected.link.output, session.config.timeout_ms)
		{ response, token } = send!(session.primitives.send!, request, session.token, session.config.credentials)?
		next = make_state(entry_point, session.api, selected.link.rel, response)?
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

	entry_url : UrlOps(url), Str -> Try(url, Error)
	entry_url = |urls, base| {
		url = (urls.parse)(base) ? |_| InvalidEntryPoint(base)
		parts = (urls.parts)(url)
		if parts.has_query or parts.has_fragment {
			return Err(InvalidEntryPoint(base))
		}
		if parts.path.ends_with("/") {
			Ok(url)
		} else {
			normalized = (urls.parse)("${(urls.format)(url)}/") ? |_| InvalidEntryPoint(base)
			Ok(normalized)
		}
	}

	target_url : UrlOps(url), url, Str -> Try(url, Error)
	target_url = |urls, base, path| {
		if path.starts_with("//") or path == "" {
			return Err(InvalidLinkTarget(path))
		}
		reference = if path.starts_with("/") {
			{ after, .. } = path.split_first("/") ? |_| InvalidLinkTarget(path)
			"./${after}"
		} else {
			path
		}
		target = (urls.resolve)(base, reference) ? |_| InvalidLinkTarget(path)
		target_parts = (urls.parts)(target)
		base_parts = (urls.parts)(base)
		if target_parts.scheme != base_parts.scheme or target_parts.host != base_parts.host or target_parts.port != base_parts.port {
			return Err(CrossOriginLink(path))
		}
		Ok(target)
	}

	make_request : Str, Model.Method, List(U8), Str, Str, U64 -> Request.Request
	make_request = |url, method, body, input, output, timeout_ms| {
		request = Request.from_method(HttpSupport.method(method))
			.with_uri(url).with_body(body).with_timeout(TimeoutMilliseconds(timeout_ms))
			.add_header("Accept", output)
		if input == "" {
			request
		} else {
			request.add_header("Content-Type", input)
		}
	}

	send! : (Request.Request => Try(Response.Response, [TransportError(Str)])), Request.Request, Str, (Str -> Str) => Try({ response : Response.Response, token : Str }, Error)
	send! = |transport!, request, token, credentials| {
		initial = send_once!(transport!, request, token)?
		challenge = HttpSupport.header(initial.headers(), "WWW-Authenticate")
		retry_token = if initial.status() == 401 and challenge != "" {
			credentials(challenge)
		} else {
			""
		}
		(response, sent_token) = if retry_token == "" {
			(initial, token)
		} else {
			(send_once!(transport!, request, retry_token)?, retry_token)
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

	send_once! : (Request.Request => Try(Response.Response, [TransportError(Str)])), Request.Request, Str => Try(Response.Response, Error)
	send_once! = |transport!, request, token| {
		with_auth = if token == "" {
			request
		} else {
			request.add_header("Authorization", token)
		}
		transport!(with_auth).map_err(|TransportError(detail)| TransportError(detail))
	}

	make_state : Str, Model.Api, Str, Response.Response -> Try(State, Error)
	make_state = |entry_point, api, rel, response| {
		headers = response.headers()
		media_type = HttpSupport.media_type(HttpSupport.header(headers, "Content-Type"))
		_ = Model.media_type(api, media_type)?
		link_fields = headers.keep_if(|entry| entry.name.caseless_ascii_equals("Link") and entry.value.trim() != "")
		wire_links = Str.join_with(link_fields.map(|entry| entry.value), ", ")
		links = Link.from_header(wire_links) ? |err| InvalidLinks(Str.inspect(err))
		known = links.keep_if(|item| Model.permits(api, Media(media_type), item.link))
		Ok({ entry_point, rel, media_type, links: known, body: response.body(), status: response.status() })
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
	base = "https://example.com/"
	response = Response.from_status(200)
		.add_header("CONTENT-TYPE", "application/RestAPI+json; charset=utf-8")
		.add_header("Link", Link.to_header({ path: "/demo", link: entry.link }))
		.add_header("link", Link.to_header({ path: "/other", link: { ..entry.link, rel: "other" } }))
	match RestClient.make_state(base, api, "", response) {
		Ok(state) => state.links == [{ path: "/demo", link: entry.link }]
		Err(_) => False
	}
}
