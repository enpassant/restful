# Roux REST server adapter

[Magyar változat](README-HU.md)

`RouxRestServer` serves the shared [JRestful API model](../core/README.md)
through Roux's native `Server.Request` and `Server.Response({})` types.
The adapter handles route selection, content negotiation, authorization,
and response links.

See the [Roux account server](../examples/account-server-roux/README.md)
for the application entry point and native request handling. The package
uses Roux v0.7.0 and its pinned `nightly-2026-10-24-f6c6cfb` compiler.

The adapter passes native HTTP operations to the [platform-independent server](../server-core/README.md).
