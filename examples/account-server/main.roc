app [Context, program] {
	accounts: "../account-core/main.roc",
	client: "../../client/main.roc",
	core: "../../core/main.roc",
	http: "https://github.com/roc-lang/http/releases/download/1.0.0/6ZUwqYhCS8PU9Mo6MF7oV82ET2o7KYb57CLKDq4cq4sS.tar.zst",
	pf: platform "https://github.com/roc-lang/basic-webserver/releases/download/0.22.0/BM2BUXA8mwbcoKPUfRV8cLtsUdnsSBPwjNLPRUJQAQ7Q.tar.zst",
	roc: "nightly-2026-11-15-f25da45",
	server: "../../server/main.roc",
	server_core: "../../server-core/main.roc",
	transport: "../../transport/main.roc",
}

import AccountStore
import AccountService
import pf.Sqlite
import pf.Server
import pf.Env
import server.RestServer

Context : { server : RestServer.Value(Sqlite.Db), db : Sqlite.Db }

program = { init!, respond!, shutdown! }

init! = || {
	port = match Env.var_str!("RESTFUL_PORT") {
		Ok(value) => U16.from_str(value) ? |_| InvalidPort(value)
		Err(VarNotFound(_)) => 8000
		Err(err) => return Err(PortEnv(err))
	}
	if port == 0 {
		return Err(InvalidPort("0"))
	}
	path = match Env.var_str!("RESTFUL_DB") {
		Ok(value) => value
		Err(VarNotFound(_)) => "accounts.sqlite"
		Err(err) => return Err(DatabaseEnv(err))
	}
	db = AccountStore.open!(path)?
	server = AccountService.server!(db)?
	access_log = Server.json_lines_access_log({ target: Server.path_without_query, max_buffered_events: 256 })
	config = Server.default_config.with_listen({ host: "127.0.0.1", port }).with_access_log(access_log)
	Ok({ config, context: { server, db } })
}

respond! = |request, { server, db }| Ok(RestServer.respond!(server, request, db))

shutdown! = |_, _| Ok({})
