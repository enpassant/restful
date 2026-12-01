# Platform-independent REST server

[Magyar változat](README-HU.md)

`ServerCore` validates the API and routes, selects transitions, negotiates
media types, applies authorization, and constructs response links.

`respond!(primitives, server, request, store)` takes the platform operations
as a `Primitives(req, ctx, res)` record. The adapter supplies the native
request and response types, constructs the handler context, and controls
how responses are written. Body reads are on demand through `body_json!`,
which takes the platform's bounded read function.

The [Basic Webserver adapter](../server/README.md) and
[Roux adapter](../server-roux/README.md) supply these operations. Each
application still owns startup, storage, and the platform lifecycle.
