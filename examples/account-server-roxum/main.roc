app [program] {
	accounts: "../account-core/main.roc",
	core: "../../core/main.roc",
	pf: platform "https://github.com/KouYuume/roxum/releases/download/v0.5.0/ABqUjryrfeS2eF4Au8BW3PSHVzBdtmTiERGfwW2FSLGR.tar.zst",
	pg: "vendor/roxum-postgres/main.roc",
	roxum_server: "../../server-roxum/main.roc",
	server_core: "../../server-core/main.roc",
}

import "config/base.toml" as base_config : Str
import AccountService
import AccountStore
import pf.Config
import pf.Handler
import pf.IpAddr
import pf.MethodRouter
import pf.Reply
import pf.RouteContext
import pf.Router
import pf.Secret
import pf.Server
import pg.Postgres
import roxum_server.RoxumRestServer

Settings : {
	listen : { port : U16 },
	database : { host : Str, port : U16, name : Str, user : Str, password_file : Str },
}
Context : { server : RoxumRestServer.Value(Postgres.Pool), db : Postgres.Pool }

program = { init!, routes: Router.build(routes, {}) }

init! : {} => Try({ model : Context, listen : Server.ListenOptions }, [StartupErr(Str)])
init! = |{}| {
	settings : Settings
	settings = Config.load!(base_config).map_err(|ConfigErr(message)| StartupErr(message))?
	database = settings.database
	password = Secret.from_file!(database.password_file).map_err(|_| StartupErr("Cannot load PostgreSQL password"))?
	db = Postgres.pool!(Postgres.Config.{
		host: database.host,
		port: database.port,
		database: database.name,
		user: database.user,
		password: Postgres.Password.Secret(password),
	}).map_err(|_| StartupErr("Cannot create PostgreSQL pool"))?
	_ = AccountStore.initialize!(db).map_err(|_| StartupErr("Cannot initialize PostgreSQL accounts table"))?
	server = AccountService.server!().map_err(|_| StartupErr("Invalid account API"))?
	Ok({
		model: { server, db },
		listen: {
			endpoint: Server.Endpoint.Tcp({ address: IpAddr.V4((127, 0, 0, 1)), port: settings.listen.port }),
			timeouts: Server.Timeouts.defaults,
			limits: Server.Limits.defaults,
			access_log: Server.AccessLog.JsonLinesWithPath,
		},
	})
}

routes : Router(Context, [], {})
routes = Router.new
	.route("/", methods)
	.route("/{*rest}", methods)

methods = MethodRouter.methods([
	MethodRouter.get(Handler.effectful(dispatch!)),
	MethodRouter.head(Handler.effectful(dispatch!)),
	MethodRouter.put(Handler.effectful(dispatch!)),
	MethodRouter.delete(Handler.effectful(dispatch!)),
])

dispatch! : Context, RouteContext({}) => Try(Reply, Reply)
dispatch! = |{ server, db }, context| Ok(RoxumRestServer.respond!(server, context.request, db))
