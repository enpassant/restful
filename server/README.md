# Roc HTTP server adapter

[Magyar változat](README-HU.md)

`RestServer.new` binds application handlers to the transition names in the shared API. `RestServer.respond!` serves the public entry point, selects registered routes by path, HTTP method and media types, and attaches links to successful responses.

The server accepts an `authenticate!` callback and an authorization predicate per route. `prepare!` supplies query parameters for outgoing links. For `HEAD`, the server can prepare headers and links without running the operation handler and always returns an empty body.

The adapter uses `basic-webserver` 0.22.0. The [account example](../examples/account-server/README.md) shows configuration and route registration.

The adapter passes native HTTP operations to the [platform-independent server](../server-core/README.md).
