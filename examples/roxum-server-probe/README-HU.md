# Roxum szerverpróba

[English](README.md)

A próba a [Roxum adaptert](../../server-roxum/README-HU.md) futtatja a
`127.0.0.1:18192` címen. A meghirdetett PUT átmenet visszaadja a beküldött
JSON-sztringet és a dekódolt query paramétert.

A projekt gyökeréből indítsd Roc 0.1.0-RC2 fordítóval.

```sh
roc run examples/roxum-server-probe/main.roc
```

Másik terminálban futtasd a kéréseket.

```sh
curl -i http://127.0.0.1:18192/
curl -I -H 'Content-Type: application/Echo+json' 'http://127.0.0.1:18192/echo?value=%C5%91'
curl -i -X PUT -H 'Content-Type: application/Echo+json' -d '"hello"' 'http://127.0.0.1:18192/echo?value=%C5%91'
```
