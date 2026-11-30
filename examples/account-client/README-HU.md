# Számlakliens

[English version](README.md)

Az `AccountDemo` a [kliensadapterrel](../../client/README-HU.md) fedezi fel
a [számla-API-t](../account-core/README-HU.md). A linkek követésével
számlát nyit, módosítja az egyenlegét, átnevezi, majd törli.

A projekt gyökeréből futtasd a `roc run examples/account-client/main.roc`
parancsot. A kliens alapból a `http://127.0.0.1:8000` címhez kapcsolódik.
Másik szerverhez állítsd be a `RESTFUL_ENTRY_POINT` változót.

A kliens a szabványos kimenetre írja a lépések HTTP-metódusát és relációját,
a válaszok státuszát és médiatípusát, a várt hibastátuszokat és a teljes
futásidőt.
