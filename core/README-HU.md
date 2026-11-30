# Közös protokollmodell

[English version](README.md)

A JRestful API-k közös, átviteltől független modellje. A `Model` az átmeneteket, kontextusokat, relációkat és médiatípusokat írja le, valamint ellenőrzi a hivatkozásaikat. A `Wire` az API-leírást olvassa és írja. A `Link` a JRestful HTTP Link értékét kezeli.

A Jackson `TypeList` formátuma két `type` mezőt tartalmaz meghatározott sorrendben. A kódoló megőrzi mindkettőt. A mellékelt Java-fixture a dekódolást és a bájtpontos újrakódolást ellenőrzi.

A projekt gyökeréből futtasd a `roc test core/main.roc` parancsot. A HTTP-integrációt a [szerver](../server/README-HU.md) és a [kliens](../client/README-HU.md) dokumentációja mutatja be.
