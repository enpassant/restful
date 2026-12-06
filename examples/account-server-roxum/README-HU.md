# Roxum számlaszerver

[English](README.md)

A számlaszerver a közös számla-API-t a
[Roxum adapterrel](../../server-roxum/README-HU.md) szolgálja ki. A számlákat
PostgreSQL tárolja. Az egyenleg és a név módosítása a tranzakció végéig
zárolja a számla sorát. Az első indítás létrehozza a számlatáblát a példához
beállított adatbázisban.

## Futtatás Podmannel

A példakönyvtárból futtasd az alábbi parancsokat Roc 0.1.0-RC2 fordítóval.
A parancssor kérésére adj meg egy helyi PostgreSQL-jelszót.

```bash
bash fetch-postgres-package.sh
touch config/local.toml
read -r -s -p 'Helyi PostgreSQL-jelszó: ' db_password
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

A számlaszervert akkor indítsd, amikor a PostgreSQL már fogad
kapcsolatokat. Később a `podman start restful-roxum-pg` paranccsal
indíthatod újra ugyanazt a konténert. Tartsd meg az eredeti jelszófájlt.
A kötet megőrzi az adatokat újraindításkor. A
[`config/base.toml`](config/base.toml) beállításait a `config/local.toml`
fájlban írhatod felül. A példa alapértelmezésben titkosítás nélküli
loopback kapcsolaton éri el a PostgreSQL-t, a HTTP-kéréseket a
`127.0.0.1:8000` címen fogadja, és JSON Lines formátumban naplózza.

A letöltőscript ellenőrzi a rögzített `roxum-postgres` 0.1.0 archívumot
és helyi csomagként bontja ki. A Roc RC2 csomagütközésként kezeli az
azonos Roxum GitHub-kiadási címke alatt szereplő két különböző
archívumazonosítót. A helyi csomag a kiadott forrásokat és azok
platformhivatkozását használja.

## Kliens

A [számlakliens](../account-client/README-HU.md) a projekt gyökeréből
indítható a hozzá rögzített Roc fordítóval.

```sh
RESTFUL_ENTRY_POINT=http://127.0.0.1:8000 roc run examples/account-client/main.roc
```

A példa ugyanazokat a Basic belépési adatokat fogadja, mint a többi
számlaszerver, és minden induláskor új Bearer tokeneket ad ki.
