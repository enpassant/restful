# Roc HTTP client adapter

[Magyar változat](README-HU.md)

`RestClient.connect!` loads the API from the entry point. The client follows links by relation, method, and media type. It preserves the entry-point path prefix for server-relative links and rejects cross-origin link targets.

Use `head!`, `get!`, `put!`, and `delete!` for common operations, or `follow!` to specify the media types explicitly. Each successful call returns a response state and an updated session. Pass that session to the next call to retain the authorization token. `data` decodes response JSON.

The adapter uses the platform's `Http.send!`. See [AccountDemo.roc](../examples/account-client/AccountDemo.roc) for an end-to-end example.
