# Roc webszerver-platform próba

[English version](README.md)

Az önálló példa a bejövő és kimenő HTTP-kéréseket, valamint a platform életciklusát próbálja ki. Alapból a `127.0.0.1:18083` címen figyel. A `RESTFUL_PROBE_URL` megadásakor egy GET kérést küld, majd kiírja a HTTP-státuszt.

A projekt gyökeréből a `roc test examples/platform-probe/main.roc` ellenőrzi a GET és a HEAD válaszok törzsét. A figyelő a `roc run examples/platform-probe/main.roc` paranccsal indítható. A [számlapélda](../account-server/README-HU.md) ugyanezt a rögzített platformot használja.
