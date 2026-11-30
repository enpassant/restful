# Core protocol model

[Magyar változat](README-HU.md)

Shared, transport-independent model for JRestful APIs. `Model` defines contexts, transitions, relations and media types and validates their references. `Wire` reads and writes the API description. `Link` handles the JRestful HTTP Link value.

The Jackson `TypeList` format has two ordered `type` fields. The codec preserves both. The included Java fixture exercises decoding and byte-for-byte re-encoding.

Run `roc test core/main.roc` from the project root. See the [server](../server/README.md) and [client](../client/README.md) for HTTP integration.
