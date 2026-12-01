# Roux REST szerveradapter

[English version](README.md)

A `RouxRestServer` a Roux natív `Server.Request` és `Server.Response({})`
típusaival szolgálja ki a közös [JRestful API-modellt](../core/README-HU.md).
Az útvonalválasztás, a tartalomegyeztetés, a jogosultságvizsgálat és a
válaszlinkek előállítása ebben az adapterben történik.

A belépési pont és a natív kéréskezelés példája a
[Roux számlaszerver](../examples/account-server-roux/README-HU.md).
A csomag a Roux v0.7.0 platformot és a hozzá tartozó
`nightly-2026-10-24-f6c6cfb` fordítót használja.

Az adapter a natív HTTP-műveleteket átadja a [platformfüggetlen szervernek](../server-core/README-HU.md).
