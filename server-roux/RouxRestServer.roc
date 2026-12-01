import core.Link
import core.Model
import pf.Server
import pf.Url

import server_core.ServerCore

RouxRestServer :: [].{
	Response : Server.Response({})
	Identity : ServerCore.Identity
	LinkParam : ServerCore.LinkParam
	Request : { http : Server.Request, identity : Identity }
	Config : ServerCore.Config(Server.Request, Response)
	Route(store) : ServerCore.Route(Request, Response, store)
	Value(store) : ServerCore.Value(Server.Request, Request, Response, store)
	ConfigError : ServerCore.ConfigError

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
	body_json! = |request, limit| ServerCore.body_json!(Server.read_body!, text, request.http, limit)

	no_prepare! : Request, store => Try(List(LinkParam), Response)
	no_prepare! = |_, _| Ok([])

	text : U16, Str -> Response
	text = |status, message| ServerCore.text(reply, status, message)

	json : U16, value -> Response where [value.encoder_for : _]
	json = |status, value| ServerCore.json(reply, text, status, value)

	new : Model.Api, Config, List(Route(store)) -> Try(Value(store), ConfigError)
	new = |api, config, routes| ServerCore.new(api, config, routes)

	respond! : Value(store), Server.Request, store => Response
	respond! = |server, request, store| ServerCore.respond!(primitives, server, request, store)

	primitives : ServerCore.Primitives(Server.Request, Request, Response)
	primitives = {
		method: |request| request.method,
		path,
		header: |request, key| Server.header(request, key) ?? "",
		context,
		reply,
		status: |value| value.status,
		headers: |value| value.headers,
		with_headers: |value, headers| { ..value, headers },
		for_head,
	}

	path : Server.Request -> Try(Str, [InvalidTarget])
	path = |request| {
		path = match request.target.split_first("?") {
			Ok({ before, .. }) => before
			Err(_) => request.target
		}
		if path.starts_with("/") {
			Ok(path)
		} else {
			Err(InvalidTarget)
		}
	}

	context : Server.Request, Identity -> Try(Request, Response)
	context = |request, identity| Ok({ http: request, identity })

	reply : U16, List(ServerCore.Header), List(U8) -> Response
	reply = |status, headers, body| { status, headers, body: Bytes(body) }

	for_head : Response -> Response
	for_head = |response| {
		headers = response.headers.keep_if(|header| !header.name.caseless_ascii_equals("Content-Length"))
		{ ..response, body: Bytes([]), headers }
	}

	add_header : Response, Str, Str -> Response
	add_header = |response, name, value| { ..response, headers: response.headers.append({ name, value }) }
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
	status(ServerCore.select(routes, "/missing", "PUT", "application/Name+json", "*/*")) == 404
		and status(ServerCore.select(routes, "/account", "GET", "application/Name+json", "*/*")) == 405
		and status(ServerCore.select(routes, "/account", "PUT", "", "*/*")) == 415
		and status(ServerCore.select(routes, "/account", "HEAD", "application/Name+json", "text/plain")) == 406
		and status(ServerCore.select(routes, "/account", "HEAD", "application/Name+json", "application/*")) == 200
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
			header = ServerCore.links(server, Model.api_media_type, [{ rel: "status", key: "query", value: "ő ;,&" }])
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
