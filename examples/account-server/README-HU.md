# Számlaszerver

[English version](README.md)

Az `AccountService` a [számla-API-t](../account-core/README-HU.md) köti a
[szerveradapterhez](../../server/README-HU.md). Az `AccountStore`
SQLite-ban tárolja a számlákat. Az olvasás és az azt követő írás közös
tranzakcióban fut.

A projekt gyökeréből futtasd a `roc run examples/account-server/main.roc`
parancsot. A szerver alapból a `127.0.0.1:8000` címen figyel. A portot a
`RESTFUL_PORT` változóval állíthatod be. Az alapértelmezett
`accounts.sqlite` fájlt a `RESTFUL_DB` változóval írhatod felül.

A demó az `admin:xxx` és `user:xxx` Basic adatokat fogadja, és a folyamat
élettartamáig érvényes, szerepkörönként külön Bearer tokent ad.
Az átnevezés és a törlés adminjogot igényel. A teljes számlafolyamatot
a [példakliens](../account-client/README-HU.md) járja végig.

A szerver a lezárt HTTP-kérésekhez soronként egy JSON-naplóbejegyzést ír a
szabványos hibakimenetre. A bejegyzés tartalmazza a metódust, az útvonalat,
a státuszt és a kérés időtartamát. Az útvonal csak a query előtti részt
tartalmazza.
