# Roc HTTP-kliensadapter

[English version](README.md)

A `RestClient.connect!` a belépési pontról tölti be az API-t. A kliens reláció, metódus és médiatípus alapján követi a linkeket. A szerverhez viszonyított linkeknél megtartja a belépési pont útvonalelőtagját, az eltérő eredetű célokat elutasítja.

A gyakori műveletekhez a `head!`, `get!`, `put!` és `delete!` használható. A `follow!` explicit médiatípus-választást is enged. Minden sikeres művelet új válaszállapotot és frissített munkamenetet ad. A következő hívásnak ezt a munkamenetet add át, hogy a hitelesítési token megmaradjon. A `data` dekódolja a JSON-választ.

Az adapter a platform `Http.send!` függvényét használja. A teljes folyamatot az [AccountDemo.roc](../examples/account-client/AccountDemo.roc) mutatja be.
