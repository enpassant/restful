# Roxum server adapter

[Magyar](README-HU.md)

`RoxumRestServer` connects [ServerCore](../server-core/README.md) to Roxum
0.5.0. Use Roc 0.1.0-RC2 and declare the same `pf` platform URL in the
application header as in [main.roc](main.roc).

Build the service with `new(api, config, routes)` and keep the result and
your store in the Roxum model. Register an effectful handler with
`Handler.effectful` and pass `context.request` to
`RoxumRestServer.respond!(server, context.request, store)`. Wrap the reply
in `Ok` for the Roxum handler. Register GET, HEAD, PUT, and DELETE on the
root and the catch-all path so ServerCore can select transitions by
method and media type. Explicit HEAD registration preserves discovery for
PUT and DELETE transitions.

The adapter exposes helpers for request headers, decoded query parameters,
bounded JSON bodies, and response construction. Supply an
`authenticate!` callback for authentication. `default_config` allows
anonymous requests. Roxum buffers request bodies for effectful handlers
and enforces the listener's body limit before the adapter applies the
application limit in `body_json!`.

See the [server probe](../examples/roxum-server-probe/README.md) for a
runnable setup.
