# Roxum szerveradapter

[English](README.md)

A `RoxumRestServer` a [közös szervermagot](../server-core/README-HU.md)
köti össze a Roxum 0.5.0 platformmal. Használd a Roc 0.1.0-RC2 fordítót
és az alkalmazás fejlécében ugyanazt a `pf` platform-URL-t add meg,
mint a [main.roc](main.roc) fájlban.

A `new(api, config, routes)` eredményét és a tárolót tedd a Roxum
modelljébe. A `Handler.effectful` kezelőben add át a kérést a
`RoxumRestServer.respond!(server, context.request, store)` függvénynek,
majd a választ csomagold `Ok` értékbe. A gyökérhez és a gyűjtőútvonalhoz
regisztráld a GET, HEAD, PUT és DELETE metódusokat. Így a közös
szervermag metódus és médiatípus szerint választhat átmenetet. A külön
HEAD kezelő a PUT és DELETE átmenetek felderítéséhez is szükséges.

Az adapter segédfüggvényeket ad a fejlécekhez, a dekódolt query
paraméterekhez, a méretkorlátos JSON-olvasáshoz és a válasz előállításához.
Hitelesítéshez adj meg `authenticate!` függvényt. A `default_config`
névtelen hozzáférést enged. A Roxum összegyűjti a kéréstörzset, és
alkalmazza a listener méretkorlátját. A `body_json!` ezután ellenőrzi
az alkalmazás által megadott korlátot.

A futtatható bekötést a [szerverpróba](../examples/roxum-server-probe/README-HU.md)
mutatja.
