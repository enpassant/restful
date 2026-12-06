app [program] {
	core: "../../core/main.roc",
	pf: platform "https://github.com/KouYuume/roxum/releases/download/v0.5.0/ABqUjryrfeS2eF4Au8BW3PSHVzBdtmTiERGfwW2FSLGR.tar.zst",
	roxum_server: "../../server-roxum/main.roc",
	server_core: "../../server-core/main.roc",
}

import core.Model
import pf.Handler
import pf.IpAddr
import pf.MethodRouter
import pf.Reply
import pf.RouteContext
import pf.Router
import pf.Server
import roxum_server.RoxumRestServer

ModelState : RoxumRestServer.Value({})

program = { init!, routes: Router.build(routes, {}) }

init! : {} => Try({ model : ModelState, listen : Server.ListenOptions }, [StartupErr(Str)])
init! = |{}| {
	api = {
		types: [Model.api_type, Model.Type.MediaType({ name: "application/Echo+json", structure: Box.box(Model.Type.ObjectType({ name: "Echo", content_json: "\"\"" })) })],
		transitions: [
			Model.api_transition,
			{
				name: "echo",
				context: Media(Model.api_media_type),
				link: { rel: "echo", method: Put, input: "application/Echo+json", output: "application/Echo+json" },
			},
		],
	}
	route = {
		name: "echo",
		path: "/echo",
		authorize: RoxumRestServer.allow_all,
		prepare!: |request, {}| {
			_ = RoxumRestServer.query_param(request, "value") ? |_| RoxumRestServer.text(400, "Missing value")
			Ok([])
		},
		handle!: |request, {}| {
			parsed : Try(Str, RoxumRestServer.Response)
			parsed = RoxumRestServer.body_json!(request, 128)
			match parsed {
				Ok(value) => RoxumRestServer.json(200, { body: value, query: RoxumRestServer.query_param(request, "value") ?? "" })
				Err(response) => response
			}
		},
	}
	model = RoxumRestServer.new(api, RoxumRestServer.default_config, [route]) ? |_| StartupErr("Invalid probe API")
	Ok({
		model,
		listen: {
			endpoint: Server.Endpoint.Tcp({ address: IpAddr.V4((127, 0, 0, 1)), port: 18192 }),
			timeouts: Server.Timeouts.defaults,
			limits: Server.Limits.defaults,
		},
	})
}

routes : Router(ModelState, [], {})
routes = Router.new
	.route("/", methods)
	.route("/{*rest}", methods)

methods = MethodRouter.methods([
	MethodRouter.get(Handler.effectful(dispatch!)),
	MethodRouter.head(Handler.effectful(dispatch!)),
	MethodRouter.put(Handler.effectful(dispatch!)),
	MethodRouter.delete(Handler.effectful(dispatch!)),
])

dispatch! : ModelState, RouteContext({}) => Try(Reply, Reply)
dispatch! = |server, context| Ok(RoxumRestServer.respond!(server, context.request, {}))
