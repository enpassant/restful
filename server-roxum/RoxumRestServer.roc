import core.Model
import pf.HeaderName
import pf.HeaderValue
import pf.Reply
import pf.Request as HttpRequest
import pf.RequestBody
import pf.Response as HttpResponse
import pf.ResponseBody
import pf.ResponseHeader
import pf.UrlEncoded
import server_core.ServerCore

RoxumRestServer :: [].{
	Identity : ServerCore.Identity
	LinkParam : ServerCore.LinkParam
	Response : { status : U16, headers : List(ServerCore.Header), body : List(U8) }
	Request : { http : HttpRequest, identity : Identity, query : List({ name : Str, value : Str }) }
	Config : ServerCore.Config(HttpRequest, Response)
	Route(store) : ServerCore.Route(Request, Response, store)
	Value(store) : ServerCore.Value(HttpRequest, Request, Response, store)
	ConfigError : ServerCore.ConfigError

	default_config : Config
	default_config = { authenticate!: allow_anonymous! }

	allow_anonymous! : HttpRequest => Try(Identity, Response)
	allow_anonymous! = |_| Ok({ user: "", permissions: [], response_authorization: "" })

	allow_all : Request -> Bool
	allow_all = |_| True

	permission : Str -> (Request -> Bool)
	permission = |name| |request| request.identity.permissions.contains(name)

	header : HttpRequest, Str -> Str
	header = |request, name| {
		for field in request.headers {
			if HeaderName.inner(field.name).caseless_ascii_equals(name) {
				return Str.from_utf8_lossy(field.value)
			}
		}
		""
	}

	query_param : Request, Str -> Try(Str, [MissingParameter(Str)])
	query_param = |request, name| {
		for pair in request.query {
			if pair.name == name {
				return Ok(pair.value)
			}
		}
		Err(MissingParameter(name))
	}

	body_json! : Request, U64 => Try(value, Response) where [value.parser_for : _]
	body_json! = |request, limit| ServerCore.body_json!(read_body!, text, request.http, limit)

	read_body! : HttpRequest, U64 => Try(List(U8), [BodyUnavailable, BodyTooLarge])
	read_body! = |request, limit| match request.body {
		RequestBody.Empty => Ok([])
		RequestBody.Bytes(bytes) => if bytes.len() <= limit { Ok(bytes) } else { Err(BodyTooLarge) }
		RequestBody.Stream(_) => Err(BodyUnavailable)
	}

	no_prepare! : Request, store => Try(List(LinkParam), Response)
	no_prepare! = |_, _| Ok([])

	text : U16, Str -> Response
	text = |status, message| ServerCore.text(reply, status, message)

	json : U16, value -> Response where [value.encoder_for : _]
	json = |status, value| ServerCore.json(reply, text, status, value)

	add_header : Response, Str, Str -> Response
	add_header = |response, name, value| { ..response, headers: response.headers.append({ name, value }) }

	new : Model.Api, Config, List(Route(store)) -> Try(Value(store), ConfigError)
	new = |api, config, routes| ServerCore.new(api, config, routes)

	respond! : Value(store), HttpRequest, store => Reply
	respond! = |server, request, store| to_reply(ServerCore.respond!(primitives, server, request, store))

	primitives : ServerCore.Primitives(HttpRequest, Request, Response)
	primitives = {
		method: |request| request.method.to_str(),
		path: |request| if request.path.starts_with("/") { Ok(request.path) } else { Err(InvalidTarget) },
		header,
		context,
		reply,
		status: |response| response.status,
		headers: |response| response.headers,
		with_headers: |response, headers| { ..response, headers },
		for_head: |response| { ..response, body: [] },
	}

	context : HttpRequest, Identity -> Try(Request, Response)
	context = |request, identity| {
		# Each field consumes at least one byte of the host-bounded request target.
		size = request.query.len()
		query = UrlEncoded.decode(request.query, { max_bytes: size, max_fields: size }) ? |_| text(400, "Malformed query")
		Ok({ http: request, identity, query })
	}

	reply : U16, List(ServerCore.Header), List(U8) -> Response
	reply = |status, headers, body| { status, headers, body }

	to_reply : Response -> Reply
	to_reply = |response| {
		var $headers = []
		for field in response.headers {
			# Roxum owns message framing and connection management.
			if !["content-length", "transfer-encoding", "connection"].any(|name| field.name.caseless_ascii_equals(name)) {
				value = match HeaderValue.from_str(field.value) {
					Ok(valid) => valid
					Err(_) => return Reply.status(500)
				}
				$headers = $headers.append(ResponseHeader.{ name: HeaderName.(field.name), value })
			}
		}
		Reply.full(HttpResponse.{ status: response.status, headers: $headers, body: ResponseBody.Bytes(response.body) })
	}
}
