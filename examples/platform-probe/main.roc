app [Context, program] {
	http: "https://github.com/roc-lang/http/releases/download/1.0.0/6ZUwqYhCS8PU9Mo6MF7oV82ET2o7KYb57CLKDq4cq4sS.tar.zst",
	pf: platform "https://github.com/roc-lang/basic-webserver/releases/download/0.22.0/BM2BUXA8mwbcoKPUfRV8cLtsUdnsSBPwjNLPRUJQAQ7Q.tar.zst",
	roc: "nightly-2026-11-15-f25da45",
}

import http.Method
import http.Request
import http.Response
import pf.Env
import pf.Http
import pf.Server
import pf.Stdout

Context : {}

program = { init!, respond!, shutdown! }

init! = || {
	match Env.var_str!("RESTFUL_PROBE_URL") {
		Ok(url) => {
			response = Http.send!(Request.from_method(Method.GET).with_uri(url))?
			status = response.status()
			Stdout.line!("HTTP ${status.to_str()}")?
			Err(
				Exit(
					if status == 200 {
						0
					} else {
						1
					},
				),
			)
		}
		Err(VarNotFound(_)) => Ok({
			config: Server.default_config.with_listen({ host: "127.0.0.1", port: 18083 }),
			context: {},
		})
		Err(err) => Err(ProbeEnv(err))
	}
}

respond! = |request, {}| {
	status = match request.target() {
		Resource({ raw_path: "/", .. }) => 200
		_ => 404
	}
	Ok(Server.respond(probe_response(request.method(), status)))
}

probe_response : Method.Method, U16 -> Response.Response
probe_response = |method, status| {
	response = Response.from_status(status)
		.add_header("Content-Type", "text/plain; charset=utf-8")
		.add_header("Link", "/; rel=\"probe\"; method=\"GET\"; type=\"\"; accept=\"text/plain\"")
	if method == Method.HEAD {
		response
	} else {
		body = if status == 200 {
			"Roc platform probe\n"
		} else {
			"Not found\n"
		}
		response.with_body(body.to_utf8())
	}
}

shutdown! = |_, {}| Ok({})

expect probe_response(Method.HEAD, 200).body() == []
expect probe_response(Method.HEAD, 404).body() == []
expect probe_response(Method.GET, 200).body() == "Roc platform probe\n".to_utf8()
expect probe_response(Method.GET, 404).body() == "Not found\n".to_utf8()
