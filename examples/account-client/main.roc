app [Context, program] {
	accounts: "../account-core/main.roc",
	client: "../../client/main.roc",
	core: "../../core/main.roc",
	http: "https://github.com/roc-lang/http/releases/download/1.0.0/6ZUwqYhCS8PU9Mo6MF7oV82ET2o7KYb57CLKDq4cq4sS.tar.zst",
	pf: platform "https://github.com/roc-lang/basic-webserver/releases/download/0.22.0/BM2BUXA8mwbcoKPUfRV8cLtsUdnsSBPwjNLPRUJQAQ7Q.tar.zst",
	roc: "nightly-2026-11-15-f25da45",
	server: "../../server/main.roc",
	transport: "../../transport/main.roc",
}

import AccountDemo
import BasicWebserver
import pf.Env
import pf.Stdout
import pf.UnixTime

Context : {}

program = { init!, respond!, shutdown! }

init! = || {
	url = match Env.var_str!("RESTFUL_ENTRY_POINT") {
		Ok(value) => value
		Err(VarNotFound(_)) => "http://127.0.0.1:8000"
		Err(err) => return Err(EntryPointEnv(err))
	}
	start = UnixTime.now!().nanos_since_epoch()
	result = AccountDemo.run!(url, BasicWebserver.primitives)
	elapsed = (UnixTime.now!().nanos_since_epoch() - start) / 1_000_000
	Stdout.line!("[account-client] Running time ${elapsed.to_str()} ms") ?? {}
	_ = result?
	_ = Stdout.line!("ROC_CLIENT_OK")?
	Err(Exit(0))
}

respond! = |_, {}| Err(ServerErr("Account client has no request handler"))

shutdown! = |_, {}| Ok({})
