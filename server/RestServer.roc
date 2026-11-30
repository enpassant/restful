import core.Link
import core.Model
import core.Wire
import http.Method
import http.Response
import pf.Server
import pf.Url
import transport.HttpSupport

RestServer :: [].{
	Identity : { user : Str, permissions : List(Str), response_authorization : Str }
	LinkParam : { rel : Str, key : Str, value : Str }
	Request : { http : Server.Request, query : List((Str, Str)), identity : Identity }
	Config : { authenticate! : Server.Request => Try(Identity, Response.Response) }
	Route(store) : {
		name : Str,
		path : Str,
		authorize : Request -> Bool,
		prepare! : Request, store => Try(List(LinkParam), Response.Response),
		handle! : Request, store => Response.Response,
	}
	Value(store) : { api : Model.Api, json : Str, routes : List({ route : Route(store), transition : Model.Transition }), config : Config }
	ConfigError : [InvalidApi(Wire.Error), UnknownTransition(Str), DuplicateRoute(Str), InvalidRoutePath(Str)]

	default_config : Config
	default_config = { authenticate!: allow_anonymous! }

	allow_anonymous! : Server.Request => Try(Identity, Response.Response)
	allow_anonymous! = |_| Ok({ user: "", permissions: [], response_authorization: "" })

	allow_all : Request -> Bool
	allow_all = |_| True

	permission : Str -> (Request -> Bool)
	permission = |name| |request| request.identity.permissions.contains(name)

	query_param : Request, Str -> Try(Str, [MissingParameter(Str)])
	query_param = |request, name| {
		for (key, value) in request.query {
			if key == name {
				return Ok(value)
			}
		}
		Err(MissingParameter(name))
	}

	body_json! : Request, U64 => Try(value, Response.Response) where [value.parser_for : _]
	body_json! = |request, limit| {
		bytes = request.http.body().with_limit(limit).read_all!() ? |_| text(400, "Unable to read request body")
		source = Str.from_utf8(bytes) ? |_| text(400, "Invalid UTF-8 request body")
		Json.parse(source).map_err(|_| text(400, "Invalid JSON request body"))
	}

	no_prepare! : Request, store => Try(List(LinkParam), Response.Response)
	no_prepare! = |_, _| Ok([])

	text : U16, Str -> Response.Response
	text = |status, body| Response.from_status(status).add_header("Content-Type", "text/plain; charset=utf-8").with_body(body.to_utf8())

	json : U16, value -> Response.Response where [value.encoder_for : _]
	json = |status, value| match Json.to_str_try(value) {
		Ok(body) => Response.from_status(status).with_body(body.to_utf8())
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

	respond! : Value(store), Server.Request, store => Server.Outcome
	respond! = |server, request, store| {
		head = request.method() == Method.HEAD
		response = dispatch!(server, request, store)
		Server.respond(
			if head {
				for_head(response)
			} else {
				response
			},
		)
	}

	for_head : Response.Response -> Response.Response
	for_head = |response| {
		headers = response.headers().keep_if(|header| !header.name.caseless_ascii_equals("Content-Length"))
		response.with_body([]).with_headers(headers)
	}

	dispatch! : Value(store), Server.Request, store => Response.Response
	dispatch! = |server, request, store| {
		method = request.method()
		target = match request.target() {
			Resource(resource) => resource
			_ => return text(400, "Malformed URL")
		}
		if target.raw_path == "/" and (method == Method.GET or method == Method.HEAD) {
			return Response.from_status(200)
				.add_header("Content-Type", Model.api_media_type)
				.add_header("Link", links(server, Model.api_media_type, []))
				.with_body(server.json.to_utf8())
		}
		identity = match (server.config.authenticate!)(request) {
			Ok(value) => value
			Err(response) => return response
		}
		headers = request.headers()
		input = HttpSupport.media_type(HttpSupport.header(headers, "Content-Type"))
		accept = HttpSupport.header(headers, "Accept")
		selected = match select(server.routes, target.raw_path, method, input, accept) {
			Ok(value) => value
			Err(response) => return response
		}
		query = match target.raw_query {
			Absent => []
			Present(raw) => match Url.parse("http://localhost/?${raw}") {
				Ok(url) => url.query_pairs()
				Err(_) => return text(400, "Malformed query")
			}
		}
		ctx = { http: request, query, identity }
		if !(selected.route.authorize)(ctx) {
			return text(403, "Forbidden")
		}
		params = match (selected.route.prepare!)(ctx, store) {
			Ok(value) => value
			Err(response) => return response
		}
		output = selected.transition.link.output
		response = if method == Method.HEAD {
			Response.from_status(200)
		} else {
			(selected.route.handle!)(ctx, store)
		}
		if response.status() < 200 or response.status() >= 300 {
			return response
		}
		headers_to_keep = response.headers().keep_if(
			|header|
				!header.name.caseless_ascii_equals("Content-Type") and !header.name.caseless_ascii_equals("Link")
					and (identity.response_authorization == "" or !header.name.caseless_ascii_equals("Authorization")),
		)
		with_headers = response.with_headers(headers_to_keep).add_header("Content-Type", output).add_header("Link", links(server, output, params))
		if identity.response_authorization == "" {
			with_headers
		} else {
			with_headers.add_header("Authorization", identity.response_authorization)
		}
	}

	select : List({ route : Route(store), transition : Model.Transition }), Str, Method.Method, Str, Str -> Try({ route : Route(store), transition : Model.Transition }, Response.Response)
	select = |routes, path, method, input, accept| {
		paths = routes.keep_if(|item| item.route.path == path)
		if paths.is_empty() {
			return Err(text(404, "Not found"))
		}
		methods = paths.keep_if(|item| method == Method.HEAD or method == HttpSupport.method(item.transition.link.method))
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
		header == "" or header.split_on(",").any(|part| ["*/*", output, "${category}/*"].contains(HttpSupport.media_type(part)))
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
		authorize: RestServer.allow_all,
		prepare!: RestServer.no_prepare!,
		handle!: |_, {}| RestServer.text(200, "ok"),
	}
	routes = [{ route, transition: entry }]
	status = |result| match result {
		Ok(_) => 200
		Err(response) => response.status()
	}
	status(RestServer.select(routes, "/missing", Method.PUT, "application/Name+json", "*/*")) == 404
		and status(RestServer.select(routes, "/account", Method.GET, "application/Name+json", "*/*")) == 405
		and status(RestServer.select(routes, "/account", Method.PUT, "", "*/*")) == 415
		and status(RestServer.select(routes, "/account", Method.HEAD, "application/Name+json", "text/plain")) == 406
		and status(RestServer.select(routes, "/account", Method.HEAD, "application/Name+json", "application/*")) == 200
}

expect {
	entry = { name: "status", context: Media(Model.api_media_type), link: { rel: "status", method: Get, input: "", output: Model.api_media_type } }
	api = { types: [Model.api_type], transitions: [Model.api_transition, entry] }
	route = {
		name: "status",
		path: "/status",
		authorize: RestServer.allow_all,
		prepare!: RestServer.no_prepare!,
		handle!: |_, {}| RestServer.text(200, "ok"),
	}
	match RestServer.new(api, RestServer.default_config, [route]) {
		Ok(server) => {
			header = RestServer.links(server, Model.api_media_type, [{ rel: "status", key: "query", value: "ő ;,&" }])
			match Link.from_header(header) {
				Ok([one]) => one.path == "/status?query=%C5%91%20%3B%2C%26" and one.link == entry.link
				_ => False
			}
		}
		Err(_) => False
	}
}

expect {
	response = RestServer.text(401, "Unauthorized")
		.add_header("WWW-Authenticate", "Basic")
		.add_header("Content-Length", "12")
	head = RestServer.for_head(response)
	head.status() == 401 and head.body() == []
		and HttpSupport.header(head.headers(), "WWW-Authenticate") == "Basic"
		and HttpSupport.header(head.headers(), "Content-Length") == ""
}
