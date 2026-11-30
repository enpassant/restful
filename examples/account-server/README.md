# Account server

[Magyar változat](README-HU.md)

`AccountService` binds the [account API](../account-core/README.md) to the
[server adapter](../../server/README.md). `AccountStore` persists the accounts
in SQLite and keeps each read-modify-write operation in one transaction.

From the project root, run `roc run examples/account-server/main.roc`.
The server listens on `127.0.0.1:8000` by default. Set `RESTFUL_PORT` to
change the port. Set `RESTFUL_DB` to override
the default database file `accounts.sqlite`.

The demo accepts Basic credentials `admin:xxx` and `user:xxx` and issues a
role-specific Bearer token for the process lifetime. Renaming and deletion
require the admin role. See the [example client](../account-client/README.md)
for the full account workflow.

The server writes one JSON access record per completed request to standard
error. It includes the method, path, status, and timing. The path omits the
query string.
