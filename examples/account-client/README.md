# Account client

[Magyar változat](README-HU.md)

`AccountDemo` uses the [client adapter](../../client/README.md) to discover
the [account API](../account-core/README.md) and follow its links through
creation, balance changes, renaming, and deletion.

From the project root, run `roc run examples/account-client/main.roc`.
The client connects to `http://127.0.0.1:8000` by default.
Set `RESTFUL_ENTRY_POINT` to use a different server URL.

The client logs the method and relation for each workflow step, the response
status and media type, the expected error statuses, and the total elapsed time
to standard output.
