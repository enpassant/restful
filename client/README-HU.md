# Roc HTTP-kliensadapter

[English version](README.md)

A `RestClient.connect!` a belépési pontról tölti be az API-t. A kliens reláció, metódus és médiatípus alapján követi a linkeket. A szerverhez viszonyított linkeknél megtartja a belépési pont útvonalelőtagját, az eltérő eredetű célokat elutasítja.

A gyakori műveletekhez a `head!`, `get!`, `put!` és `delete!` használható. A `follow!` explicit médiatípus-választást is enged. Minden sikeres művelet új válaszállapotot és frissített munkamenetet ad. A következő hívásnak ezt a munkamenetet add át, hogy a hitelesítési token megmaradjon. A `data` dekódolja a JSON-választ.

A `RestClient.connect!(config, primitives)` egy `Primitives(url)` rekordot
fogad. A `send!` függvény a közös `roc-lang/http` kérés- és válaszobjektumokat
használja. A `urls` műveletei elemzik, feloldják, szöveggé alakítják és
vizsgálhatóvá teszik az URL-t. Az eredet és az útvonalelőtag ellenőrzése
a kliensben marad. A HTTP-küldés tartsa be az időkorlátot, korlátozza
a válasz méretét, és az átirányítás kezelését hagyja a hívóra, hogy a
hitelesítési adat ne kerülhessen más eredetű szerverhez.

A [Basic Webserver kötései](../examples/account-client/BasicWebserver.roc)
adják át ezeket a műveleteket a [számlapéldának](../examples/account-client/AccountDemo.roc).
