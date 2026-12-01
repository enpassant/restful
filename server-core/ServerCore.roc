import core.Link
import core.Model
import core.Wire

ServerCore :: [].{
	Header : { name : Str, value : Str }
	Identity : { user : Str, permissions : List(Str), response_authorization : Str }
	LinkParam : { rel : Str, key : Str, value : Str }
	Config(req, res) : { authenticate! : req => Try(Identity, res) }
	Route(ctx, res, store) : {
		name : Str,
		path : Str,
		authorize : ctx -> Bool,
		prepare! : ctx, store => Try(List(LinkParam), res),
		handle! : ctx, store => res,
	}
	Resolved(ctx, res, store) : { route : Route(ctx, res, store), transition : Model.Transition }
	Value(req, ctx, res, store) : { api : Model.Api, json : Str, routes : List(Resolved(ctx, res, store)), config : Config(req, res) }
	ConfigError : [InvalidApi(Wire.Error), UnknownTransition(Str), DuplicateRoute(Str), InvalidRoutePath(Str)]

	Primitives(req, ctx, res) : {
		method : req -> Str,
		path : req -> Try(Str, [InvalidTarget]),
		header : req, Str -> Str,
		context : req, Identity -> Try(ctx, res),
		reply : U16, List(Header), List(U8) -> res,
		status : res -> U16,
		headers : res -> List(Header),
		with_headers : res, List(Header) -> res,
		for_head : res -> res,
	}

	new : Model.Api, Config(req, res), List(Route(ctx, res, store)) -> Try(Value(req, ctx, res, store), ConfigError)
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

	respond! : Primitives(req, ctx, res), Value(req, ctx, res, store), req, store => res
	respond! = |ops, server, request, store| {
		method = (ops.method)(request)
		response = dispatch!(ops, server, request, method, store)
		if method == "HEAD" {
			(ops.for_head)(response)
		} else {
			response
		}
	}

	dispatch! : Primitives(req, ctx, res), Value(req, ctx, res, store), req, Str, store => res
	dispatch! = |ops, server, request, method, store| {
		path = match (ops.path)(request) {
			Ok(value) => value
			Err(_) => return text(ops.reply, 400, "Malformed URL")
		}
		if path == "/" and (method == "GET" or method == "HEAD") {
			return (ops.reply)(
				200,
				[
					{ name: "Content-Type", value: Model.api_media_type },
					{ name: "Link", value: links(server, Model.api_media_type, []) },
				],
				server.json.to_utf8(),
			)
		}
		identity = match (server.config.authenticate!)(request) {
			Ok(value) => value
			Err(response) => return response
		}
		input = media_type((ops.header)(request, "Content-Type"))
		accept = (ops.header)(request, "Accept")
		selected = match select(server.routes, path, method, input, accept) {
			Ok(value) => value
			Err({ status, message }) => return text(ops.reply, status, message)
		}
		ctx = match (ops.context)(request, identity) {
			Ok(value) => value
			Err(response) => return response
		}
		if !(selected.route.authorize)(ctx) {
			return text(ops.reply, 403, "Forbidden")
		}
		params = match (selected.route.prepare!)(ctx, store) {
			Ok(value) => value
			Err(response) => return response
		}
		response = if method == "HEAD" {
			(ops.reply)(200, [], [])
		} else {
			(selected.route.handle!)(ctx, store)
		}
		status = (ops.status)(response)
		if status < 200 or status >= 300 {
			return response
		}
		output = selected.transition.link.output
		headers = (ops.headers)(response).keep_if(
			|header|
				!header.name.caseless_ascii_equals("Content-Type") and !header.name.caseless_ascii_equals("Link")
					and (identity.response_authorization == "" or !header.name.caseless_ascii_equals("Authorization")),
		)
			.append({ name: "Content-Type", value: output })
			.append({ name: "Link", value: links(server, output, params) })
		next_headers = if identity.response_authorization == "" {
			headers
		} else {
			headers.append({ name: "Authorization", value: identity.response_authorization })
		}
		(ops.with_headers)(response, next_headers)
	}

	text : (U16, List(Header), List(U8) -> res), U16, Str -> res
	text = |reply, status, message| reply(status, [{ name: "Content-Type", value: "text/plain; charset=utf-8" }], message.to_utf8())

	body_json! : (req, U64 => Try(List(U8), err)), (U16, Str -> res), req, U64 => Try(value, res) where [value.parser_for : _]
	body_json! = |read!, error_response, request, limit| {
		bytes = read!(request, limit) ? |_| error_response(400, "Unable to read request body")
		source = Str.from_utf8(bytes) ? |_| error_response(400, "Invalid UTF-8 request body")
		Json.parse(source).map_err(|_| error_response(400, "Invalid JSON request body"))
	}

	json : (U16, List(Header), List(U8) -> res), (U16, Str -> res), U16, value -> res where [value.encoder_for : _]
	json = |reply, error_response, status, value| match Json.to_str_try(value) {
		Ok(body) => reply(status, [], body.to_utf8())
		Err(_) => error_response(500, "Unable to encode response")
	}

	select : List(Resolved(ctx, res, store)), Str, Str, Str, Str -> Try(Resolved(ctx, res, store), { status : U16, message : Str })
	select = |routes, path, method, input, accept| {
		paths = routes.keep_if(|item| item.route.path == path)
		if paths.is_empty() {
			return Err({ status: 404, message: "Not found" })
		}
		methods = paths.keep_if(|item| method == "HEAD" or method == Model.method_name(item.transition.link.method))
		if methods.is_empty() {
			return Err({ status: 405, message: "Method not allowed" })
		}
		inputs = methods.keep_if(|item| item.transition.link.input == "" or item.transition.link.input == input)
		if inputs.is_empty() {
			return Err({ status: 415, message: "Unsupported media type" })
		}
		for item in inputs {
			if accepts(accept, item.transition.link.output) {
				return Ok(item)
			}
		}
		Err({ status: 406, message: "Not acceptable" })
	}

	accepts : Str, Str -> Bool
	accepts = |header, output| {
		category = output.split_on("/").get(0) ?? ""
		header == "" or header.split_on(",").any(|part| ["*/*", output, "${category}/*"].contains(media_type(part)))
	}

	media_type : Str -> Str
	media_type = |header| match header.split_first(";") {
		Ok({ before, .. }) => before.trim()
		Err(_) => header.trim()
	}

	links : Value(req, ctx, res, store), Str, List(LinkParam) -> Str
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
