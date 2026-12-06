# Roxum account server

[Magyar](README-HU.md)

The account server runs the shared account API through the
[Roxum adapter](../../server-roxum/README.md). PostgreSQL stores the
accounts. Updates to a balance or name lock the account row for the
duration of the transaction. The first startup creates the accounts
table in the database configured for this example.

## Run with Podman

Use Roc 0.1.0-RC2. From this example directory, run the setup below.
Choose a local PostgreSQL password when prompted.

```bash
bash fetch-postgres-package.sh
touch config/local.toml
read -r -s -p 'Local PostgreSQL password: ' db_password
printf '\n'
(umask 077; printf '%s' "$db_password" > config/postgres-password)
unset db_password
podman volume create restful-roxum-pg
podman run -d --name restful-roxum-pg \
  -p 127.0.0.1:15432:5432 \
  -e POSTGRES_USER=restful -e POSTGRES_DB=restful \
  -e POSTGRES_PASSWORD_FILE=/run/secrets/restful-postgres \
  -v "$PWD/config/postgres-password:/run/secrets/restful-postgres:ro,Z" \
  -v restful-roxum-pg:/var/lib/postgresql/data \
  docker.io/library/postgres:17
podman exec restful-roxum-pg pg_isready -U restful -d restful
roc run main.roc
```

Start the app once PostgreSQL accepts connections. On later runs, reuse the
container with `podman start restful-roxum-pg` and keep the original
password file. The volume persists across restarts. Use
`config/local.toml` to override settings in
[`config/base.toml`](config/base.toml). The example defaults to plain
PostgreSQL traffic on loopback and listens on `127.0.0.1:8000`. It
writes access logs in JSON lines format.

The fetch script verifies the pinned `roxum-postgres` 0.1.0 archive and
installs it as a local package. Roc RC2 treats the two different archive
hashes under the same Roxum GitHub release tag as a package conflict.
The local package preserves the published sources and their platform URL.

## Client

Run the [account client](../account-client/README.md) from the project
root using its pinned Roc compiler.

```sh
RESTFUL_ENTRY_POINT=http://127.0.0.1:8000 roc run examples/account-client/main.roc
```

The example accepts the same Basic credentials as the other account
servers and issues fresh Bearer tokens on each server start.
