import core.Link
import core.Model
import http.Response
import pf.Server
import pf.Url
import transport.HttpSupport

import server_core.ServerCore

RestServer :: [].{
	Identity : ServerCore.Identity
	LinkParam : ServerCore.LinkParam
	Request : { http : Server.Request, identity : Identity, query : List((Str, Str)) }
	Config : ServerCore.Config(Server.Request, Response.Response)
	Route(store) : ServerCore.Route(Request, Response.Response, store)
	Value(store) : ServerCore.Value(Server.Request, Request, Response.Response, store)
	ConfigError : ServerCore.ConfigError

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
	body_json! = |request, limit| ServerCore.body_json!(|req, max| req.body().with_limit(max).read_all!(), text, request.http, limit)

	no_prepare! : Request, store => Try(List(LinkParam), Response.Response)
	no_prepare! = |_, _| Ok([])

	text : U16, Str -> Response.Response
	text = |status, message| ServerCore.text(reply, status, message)

	json : U16, value -> Response.Response where [value.encoder_for : _]
	json = |status, value| ServerCore.json(reply, text, status, value)

	new : Model.Api, Config, List(Route(store)) -> Try(Value(store), ConfigError)
	new = |api, config, routes| ServerCore.new(api, config, routes)

	respond! : Value(store), Server.Request, store => Server.Outcome
	respond! = |server, request, store| Server.respond(ServerCore.respond!(primitives, server, request, store))

	primitives : ServerCore.Primitives(Server.Request, Request, Response.Response)
	primitives = {
		method: |request| request.method().to_str(),
		path,
		header: |request, key| HttpSupport.header(request.headers(), key),
		context,
		reply,
		status: Response.status,
		headers: Response.headers,
		with_headers: Response.with_headers,
		for_head,
	}

	path : Server.Request -> Try(Str, [InvalidTarget])
	path = |request| match request.target() {
		Resource({ raw_path, .. }) => Ok(raw_path)
		_ => Err(InvalidTarget)
	}

	context : Server.Request, Identity -> Try(Request, Response.Response)
	context = |request, identity| {
		query = match request.target() {
			Resource({ raw_query: Absent, .. }) => []
			Resource({ raw_query: Present(raw), .. }) => match Url.parse("http://localhost/?${raw}") {
				Ok(url) => url.query_pairs()
				Err(_) => return Err(text(400, "Malformed query"))
			}
			_ => return Err(text(400, "Malformed URL"))
		}
		Ok({ http: request, query, identity })
	}

	reply : U16, List(ServerCore.Header), List(U8) -> Response.Response
	reply = |status, headers, body| Response.from_status(status).with_headers(headers).with_body(body)

	for_head : Response.Response -> Response.Response
	for_head = |response| {
		headers = response.headers().keep_if(|header| !header.name.caseless_ascii_equals("Content-Length"))
		response.with_body([]).with_headers(headers)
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
		authorize: RestServer.allow_all,
		prepare!: RestServer.no_prepare!,
		handle!: |_, {}| RestServer.text(200, "ok"),
	}
	match RestServer.new(api, RestServer.default_config, [route]) {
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
	response = RestServer.text(401, "Unauthorized")
		.add_header("WWW-Authenticate", "Basic")
		.add_header("Content-Length", "12")
	head = RestServer.for_head(response)
	head.status() == 401 and head.body() == []
		and HttpSupport.header(head.headers(), "WWW-Authenticate") == "Basic"
		and HttpSupport.header(head.headers(), "Content-Length") == ""
}
