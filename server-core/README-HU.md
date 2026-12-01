# Platformfüggetlen REST-szerver

[English version](README.md)

A `ServerCore` ellenőrzi az API-t és az útvonalakat, átmenetet választ,
egyezteti a médiatípusokat, ellenőrzi a jogosultságot és előállítja a
válaszlinkeket.

A `respond!(primitives, server, request, store)` a platformműveleteket
`Primitives(req, ctx, res)` rekordban kapja. Az adapter adja a natív
kérés- és választípust, elkészíti a kezelő kontextusát és összeállítja a
natív választ. A `body_json!` igény szerint olvassa a törzset az átadott,
méretkorlátos platformfüggvénnyel.

A műveleteket a [Basic Webserver adapter](../server/README-HU.md) és
a [Roux adapter](../server-roux/README-HU.md) valósítja meg. Az indítás,
az adattárolás és a platform életciklusa az alkalmazáshoz tartozik.
