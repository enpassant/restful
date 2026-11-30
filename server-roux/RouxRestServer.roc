import core.Link
import core.Model
import core.Wire
import pf.Server
import pf.Url

RouxRestServer :: [].{
	Response : Server.Response({})
	Identity : { user : Str, permissions : List(Str), response_authorization : Str }
	LinkParam : { rel : Str, key : Str, value : Str }
	Request : { http : Server.Request, identity : Identity }
	Config : { authenticate! : Server.Request => Try(Identity, Response) }
	Route(store) : {
		name : Str,
		path : Str,
		authorize : Request -> Bool,
		prepare! : Request, store => Try(List(LinkParam), Response),
		handle! : Request, store => Response,
	}
	Value(store) : { api : Model.Api, json : Str, routes : List({ route : Route(store), transition : Model.Transition }), config : Config }
	ConfigError : [InvalidApi(Wire.Error), UnknownTransition(Str), DuplicateRoute(Str), InvalidRoutePath(Str)]

	default_config : Config
	default_config = { authenticate!: allow_anonymous! }

	allow_anonymous! : Server.Request => Try(Identity, Response)
	allow_anonymous! = |_| Ok({ user: "", permissions: [], response_authorization: "" })

	allow_all : Request -> Bool
	allow_all = |_| True

	permission : Str -> (Request -> Bool)
	permission = |name| |request| request.identity.permissions.contains(name)

	query_param : Request, Str -> Try(Str, [MissingParameter(Str)])
	query_param = |request, name| {
		Url.query_value(request.http.target, name).map_err(|_| MissingParameter(name))
	}

	body_json! : Request, U64 => Try(value, Response) where [value.parser_for : _]
	body_json! = |request, limit| {
		bytes = Server.read_body!(request.http, limit) ? |_| text(400, "Unable to read request body")
		source = Str.from_utf8(bytes) ? |_| text(400, "Invalid UTF-8 request body")
		Json.parse(source).map_err(|_| text(400, "Invalid JSON request body"))
	}

	no_prepare! : Request, store => Try(List(LinkParam), Response)
	no_prepare! = |_, _| Ok([])

	text : U16, Str -> Response
	text = |status, body| { status, headers: [{ name: "Content-Type", value: "text/plain; charset=utf-8" }], body: Text(body) }

	json : U16, value -> Response where [value.encoder_for : _]
	json = |status, value| match Json.to_str_try(value) {
		Ok(body) => { status, headers: [], body: Bytes(body.to_utf8()) }
		Err(_) => text(500, "Unable to encode response")
	}

	new : Model.Api, Config, List(Route(store)) -> Try(Value(store), ConfigError)
	new = |api, config, routes| {
		encoded = Wire.to_json(api) ? InvalidApi
		var $resolved = []
		for route in routes {
			entry = Model.transition(api, route.name)?
			if $resolved.any(|existing| existing.transition.name == entry.name) {
				return Err(DuplicateRoute(route.name))
			}
			if !route.path.starts_with("/") or route.path.starts_with("//") or route.path.to_utf8().any(|byte| byte <= 32 or byte == 127)
				or ["?", "#", ",", ";", "\""].any(|separator| route.path.contains(separator)) {
				return Err(InvalidRoutePath(route.path))
			}
			$resolved = $resolved.append({ route, transition: entry })
		}
		Ok({ api, config, json: encoded, routes: $resolved })
	}

	respond! : Value(store), Server.Request, store => Response
	respond! = |server, request, store| {
		head = request.method == "HEAD"
		response = dispatch!(server, request, store)
		if head {
			for_head(response)
		} else {
			response
		}
	}

	for_head : Response -> Response
	for_head = |response| {
		headers = response.headers.keep_if(|header| !header.name.caseless_ascii_equals("Content-Length"))
		{ ..response, body: Bytes([]), headers }
	}

	dispatch! : Value(store), Server.Request, store => Response
	dispatch! = |server, request, store| {
		method = request.method
		path = match request.target.split_first("?") {
			Ok({ before, .. }) => before
			Err(_) => request.target
		}
		if !path.starts_with("/") {
			return text(400, "Malformed URL")
		}
		if path == "/" and (method == "GET" or method == "HEAD") {
			return {
				status: 200,
				headers: [
					{ name: "Content-Type", value: Model.api_media_type },
					{ name: "Link", value: links(server, Model.api_media_type, []) },
				],
				body: Bytes(server.json.to_utf8()),
			}
		}
		identity = match (server.config.authenticate!)(request) {
			Ok(value) => value
			Err(response) => return response
		}
		input = media_type(Server.header(request, "Content-Type") ?? "")
		accept = Server.header(request, "Accept") ?? ""
		selected = match select(server.routes, path, method, input, accept) {
			Ok(value) => value
			Err(response) => return response
		}
		ctx = { http: request, identity }
		if !(selected.route.authorize)(ctx) {
			return text(403, "Forbidden")
		}
		params = match (selected.route.prepare!)(ctx, store) {
			Ok(value) => value
			Err(response) => return response
		}
		output = selected.transition.link.output
		response = if method == "HEAD" {
			Server.status_response(200)
		} else {
			(selected.route.handle!)(ctx, store)
		}
		if response.status < 200 or response.status >= 300 {
			return response
		}
		headers_to_keep = response.headers.keep_if(
			|header|
				!header.name.caseless_ascii_equals("Content-Type") and !header.name.caseless_ascii_equals("Link")
					and (identity.response_authorization == "" or !header.name.caseless_ascii_equals("Authorization")),
		)
		with_headers = add_header(add_header({ ..response, headers: headers_to_keep }, "Content-Type", output), "Link", links(server, output, params))
		if identity.response_authorization == "" {
			with_headers
		} else {
			add_header(with_headers, "Authorization", identity.response_authorization)
		}
	}

	select : List({ route : Route(store), transition : Model.Transition }), Str, Str, Str, Str -> Try({ route : Route(store), transition : Model.Transition }, Response)
	select = |routes, path, method, input, accept| {
		paths = routes.keep_if(|item| item.route.path == path)
		if paths.is_empty() {
			return Err(text(404, "Not found"))
		}
		methods = paths.keep_if(|item| method == "HEAD" or method == Model.method_name(item.transition.link.method))
		if methods.is_empty() {
			return Err(text(405, "Method not allowed"))
		}
		inputs = methods.keep_if(|item| item.transition.link.input == "" or item.transition.link.input == input)
		if inputs.is_empty() {
			return Err(text(415, "Unsupported media type"))
		}
		for item in inputs {
			if accepts(accept, item.transition.link.output) {
				return Ok(item)
			}
		}
		Err(text(406, "Not acceptable"))
	}

	accepts : Str, Str -> Bool
	accepts = |header, output| {
		category = output.split_on("/").get(0) ?? ""
		header == "" or header.split_on(",").any(|part| ["*/*", output, "${category}/*"].contains(media_type(part)))
	}

	add_header : Response, Str, Str -> Response
	add_header = |response, name, value| { ..response, headers: response.headers.append({ name, value }) }

	media_type : Str -> Str
	media_type = |header| match header.split_first(";") {
		Ok({ before, .. }) => before.trim()
		Err(_) => header.trim()
	}

	links : Value(store), Str, List(LinkParam) -> Str
	links = |server, context, params| {
		var $headers = []
		for entry in server.api.transitions {
			if entry.context == Media(context) {
				for item in server.routes {
					if item.transition.name == entry.name {
						query = params.keep_if(|param| param.rel == entry.link.rel).map(|param| "${encode(param.key)}=${encode(param.value)}")
						path = if query.is_empty() {
							item.route.path
						} else {
							"${item.route.path}?${Str.join_with(query, "&")}"
						}
						$headers = $headers.append(Link.to_header({ path, link: entry.link }))
					}
				}
			}
		}
		Str.join_with($headers, ", ")
	}

	encode : Str -> Str
	encode = |value| {
		hex = "0123456789ABCDEF".to_utf8()
		var $bytes = []
		for byte in value.to_utf8() {
			if (byte >= 65 and byte <= 90) or (byte >= 97 and byte <= 122) or (byte >= 48 and byte <= 57) or [45, 46, 95, 126].contains(byte) {
				$bytes = $bytes.append(byte)
			} else {
				$bytes = $bytes.concat([37, hex.get((byte / 16).to_u64()) ?? 48, hex.get((byte % 16).to_u64()) ?? 48])
			}
		}
		Str.from_utf8_lossy($bytes)
	}
}

expect {
	entry = { name: "write", context: Root, link: { rel: "write", method: Put, input: "application/Name+json", output: "application/Account+json" } }
	route = {
		name: "write",
		path: "/account",
		authorize: RouxRestServer.allow_all,
		prepare!: RouxRestServer.no_prepare!,
		handle!: |_, {}| RouxRestServer.text(200, "ok"),
	}
	routes = [{ route, transition: entry }]
	status = |result| match result {
		Ok(_) => 200
		Err(response) => response.status
	}
	status(RouxRestServer.select(routes, "/missing", "PUT", "application/Name+json", "*/*")) == 404
		and status(RouxRestServer.select(routes, "/account", "GET", "application/Name+json", "*/*")) == 405
		and status(RouxRestServer.select(routes, "/account", "PUT", "", "*/*")) == 415
		and status(RouxRestServer.select(routes, "/account", "HEAD", "application/Name+json", "text/plain")) == 406
		and status(RouxRestServer.select(routes, "/account", "HEAD", "application/Name+json", "application/*")) == 200
}

expect {
	entry = { name: "status", context: Media(Model.api_media_type), link: { rel: "status", method: Get, input: "", output: Model.api_media_type } }
	api = { types: [Model.api_type], transitions: [Model.api_transition, entry] }
	route = {
		name: "status",
		path: "/status",
		authorize: RouxRestServer.allow_all,
		prepare!: RouxRestServer.no_prepare!,
		handle!: |_, {}| RouxRestServer.text(200, "ok"),
	}
	match RouxRestServer.new(api, RouxRestServer.default_config, [route]) {
		Ok(server) => {
			header = RouxRestServer.links(server, Model.api_media_type, [{ rel: "status", key: "query", value: "ő ;,&" }])
			match Link.from_header(header) {
				Ok([one]) => one.path == "/status?query=%C5%91%20%3B%2C%26" and one.link == entry.link
				_ => False
			}
		}
		Err(_) => False
	}
}

expect {
	response = RouxRestServer.add_header(RouxRestServer.add_header(RouxRestServer.text(401, "Unauthorized"), "WWW-Authenticate", "Basic"), "Content-Length", "12")
	head = RouxRestServer.for_head(response)
	head.status == 401 and head.body == Bytes([])
		and head.headers.any(|h| h.name == "WWW-Authenticate" and h.value == "Basic")
		and !head.headers.any(|h| h.name == "Content-Length")
}
