import client.RestClient
import pf.Http
import pf.Url

BasicWebserver :: [].{
	# Keep the platform's bounded response handling and HTTP defaults.
	primitives : RestClient.Primitives(Url.Url)
	primitives = { send!: |request| Http.send!(request).map_err(|err| TransportError(Str.inspect(err))), urls }

	urls : RestClient.UrlOps(Url.Url)
	urls = {
		parse: |source| Url.parse(source).map_err(|_| InvalidUrl),
		resolve: |base, ref| base.resolve(ref).map_err(|_| InvalidUrl),
		format: Url.to_str,
		parts: |url| {
			scheme: url.scheme(),
			host: url.host(),
			port: url.port(),
			path: url.path(),
			has_query: url.query() != None,
			has_fragment: url.fragment() != None,
		},
	}
}

expect {
	base = RestClient.entry_url(BasicWebserver.urls, "https://example.com/mount") ?? crash "invalid test base"
	match RestClient.target_url(BasicWebserver.urls, base, "/auth/account?accountNumber=42") {
		Ok(url) => url.to_str() == "https://example.com/mount/auth/account?accountNumber=42"
		Err(_) => False
	}
}

expect {
	base = RestClient.entry_url(BasicWebserver.urls, "https://example.com/mount") ?? crash "invalid test base"
	match RestClient.target_url(BasicWebserver.urls, base, "https://example.com:8443/auth") {
		Err(CrossOriginLink(_)) => True
		_ => False
	}
}
