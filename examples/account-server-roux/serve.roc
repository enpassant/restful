app [Context, program] {
	accounts: "../account-core/main.roc",
	core: "../../core/main.roc",
	pf: platform "https://github.com/Eldhus/roux/releases/download/v0.7.0/BGApYDUtwnWb66HGcqeresBmn2n2a5FaP1xZjsLQF39B.tar.zst",
	roc: "nightly-2026-10-24-f6c6cfb",
	roux_server: "../../server-roux/main.roc",
	server_core: "../../server-core/main.roc",
}

import AccountService
import AccountStore
import pf.Server
import pf.Sqlite
import pf.Stderr
import roux_server.RouxRestServer

Context : { server : RouxRestServer.Value(Sqlite.Db), db : Sqlite.Db }

program = { init!, respond!, hole }

init! = || {
	server = AccountService.server!()?
	db = AccountStore.open!("roux-accounts.sqlite")?
	Ok({ config: { port: 8000, static_dir: "" }, context: { server, db } })
}

respond! : Server.Request, Context => Try(RouxRestServer.Response, [])
respond! = |request, { server, db }| {
	response = RouxRestServer.respond!(server, request, db)
	path = match request.target.split_first("?") {
		Ok({ before, .. }) => before
		Err(_) => request.target
	}
	Stderr.line!(Json.to_str({ method: request.method, status: response.status, path }))
	Ok(response)
}

hole : {} -> Str
hole = |{}| ""
