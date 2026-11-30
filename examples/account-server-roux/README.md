# Roux account server

[Magyar változat](README-HU.md)

`AccountStore` persists the shared [account model](../account-core/README.md)
in SQLite on Roux. The `main.roc` file is the store package entry point. `serve.roc` is the server application. Open the
store at application startup. Reads and writes use the native Roux request.
Read the request body before a mutation. On failure, return an error status
so Roux rolls back the request's uncommitted write transaction.

The Roux v0.7.0 platform is pinned to Roc `nightly-2026-10-24-f6c6cfb`.

The schema and queries are under `db/`. After modifying SQL, regenerate the
Roc files from the project root with the Roux v0.7.0 tool.

```sh
roux-db gen examples/account-server-roux/db
```

Use a fresh database file for the Roux example. Its schema uses a `STRICT`
table. Importing a database created by the Basic Webserver example requires
a separate migration.

## Run

From the project root on Linux, use the pinned Roux-compatible Roc compiler.
The first line of the token file is the admin token and the second is the
user token. Tokens remain valid while the server uses the same file.

```sh
(umask 077; set -C; { openssl rand -hex 32 && openssl rand -hex 32; } > roux-account-tokens)
roc build --output=/tmp/restful-roux-server examples/account-server-roux/serve.roc
ROUX_PORT=18087 /tmp/restful-roux-server
```

The default port is 8000 and the default database is `roux-accounts.sqlite`.
Set `ROUX_DATABASE` to use a different database file. Point the existing
[account client](../account-client/README.md) at the server with
`RESTFUL_ENTRY_POINT=http://127.0.0.1:18087`.

## Editor import resolution

Open `examples/account-server-roux/` as a separate workspace to edit
the example. The Roc language server uses its `main.roc` package aliases
to resolve Roux HTTP and SQLite types. Open `server-roux/` as the
workspace root to edit the adapter itself. Use `experimental-lsp` from
the pinned October Roc compiler in both workspaces. The repository root
workspace selects Basic Webserver.
