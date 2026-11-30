# Roux számlaszerver

[English version](README.md)

Az `AccountStore` a közös [számlamodell](../account-core/README-HU.md) Roux
platformra épülő SQLite-tárolója. A `main.roc` a tároló csomagbelépési pontja, a `serve.roc` a szerveralkalmazás.
A tárolót az alkalmazás indulásakor kell megnyitni. Az olvasás és a
módosítás a natív Roux kéréshez kötődik. A kezelő a művelet előtt olvassa
be a kéréstörzset, majd hiba esetén hibastátusszal tér vissza, hogy a
Roux visszagörgesse a nyitva maradt írási tranzakciót.

A Roux v0.7.0 platformhoz a Roc `nightly-2026-10-24-f6c6cfb` fordító tartozik.

A séma és a lekérdezések a `db/` alatt vannak. SQL-módosítás után a
Roux v0.7.0 eszközével, a projekt gyökeréből generáld újra a Roc-fájlokat.

```sh
roux-db gen examples/account-server-roux/db
```

Új adatbázisfájlt használj a Roux példához. A Roux sémája `STRICT`
táblát használ, ezért a Basic Webserver által létrehozott adatbázis
átvételéhez külön migráció kell.

## Indítás

Linuxon, a Rouxhoz rögzített Roc fordítóval futtasd a projekt gyökeréből.
A tokenfájl első sora az admin, a második a user tokenje. A tokenek
addig érvényesek, amíg a szerver ugyanazt a fájlt használja.

```sh
(umask 077; set -C; { openssl rand -hex 32 && openssl rand -hex 32; } > roux-account-tokens)
roc build --output=/tmp/restful-roux-server examples/account-server-roux/serve.roc
ROUX_PORT=18087 /tmp/restful-roux-server
```

A szerver alapértelmezett portja 8000, adatbázisa `roux-accounts.sqlite`.
Az adatbázis útvonala a `ROUX_DATABASE` változóval állítható.
A meglévő [számlakliens](../account-client/README-HU.md) a
`RESTFUL_ENTRY_POINT=http://127.0.0.1:18087` címmel használható.

## Szerkesztői importfeloldás

A Roux példához az `examples/account-server-roux/` könyvtárat nyisd meg
külön munkaterületként. A Roc nyelvi szerver az itt lévő `main.roc`
csomagaliasai alapján oldja fel a Roux HTTP- és SQLite-típusait. Magának
az adapternek a szerkesztéséhez a `server-roux/` legyen a munkaterület
gyökere. Mindkettőhöz a fenti októberi Roc fordító `experimental-lsp`
parancsát használd. A projekt gyökérmunkaterülete a Basic Webserver
platformot választja.
