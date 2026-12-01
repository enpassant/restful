# Roc HTTP-szerveradapter

[English version](README.md)

A `RestServer.new` az API átmenetneveihez rendeli az alkalmazás kezelőit. A `RestServer.respond!` kiszolgálja a nyilvános belépési pontot, útvonal, HTTP-metódus és médiatípus alapján választ kezelőt, majd a sikeres válaszokhoz linkeket ad.

A szerver `authenticate!` függvényt és útvonalanként jogosultságvizsgálatot fogad. A `prepare!` a válaszlinkek query paramétereit készíti elő. `HEAD` esetén a szerver az üzleti kezelő meghívása nélkül készíti elő a fejléceket és a linkeket, üres választesttel.

Az adapter a `basic-webserver` 0.22.0 platformot használja. A konfigurációt és az útvonalak regisztrációját a [számlapélda](../examples/account-server/README-HU.md) mutatja be.

Az adapter a natív HTTP-műveleteket átadja a [platformfüggetlen szervernek](../server-core/README-HU.md).
