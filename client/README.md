# Roc HTTP client adapter

[Magyar változat](README-HU.md)

`RestClient.connect!` loads the API from the entry point. The client follows links by relation, method, and media type. It preserves the entry-point path prefix for server-relative links and rejects cross-origin link targets.

Use `head!`, `get!`, `put!`, and `delete!` for common operations, or `follow!` to specify the media types explicitly. Each successful call returns a response state and an updated session. Pass that session to the next call to retain the authorization token. `data` decodes response JSON.

`RestClient.connect!(config, primitives)` takes a `Primitives(url)` record.
Pass a `send!` function using the shared `roc-lang/http` request and response
types, and `urls` operations for parsing, resolving, formatting, and inspecting
URLs. The client owns the origin and mount-prefix checks. The transport must
honor the request timeout, bound the response body, and leave redirects to the
caller so credentials cannot be forwarded to another origin.

The [Basic Webserver bindings](../examples/account-client/BasicWebserver.roc)
provide these operations for the [account example](../examples/account-client/AccountDemo.roc).
