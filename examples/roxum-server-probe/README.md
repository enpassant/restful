# Roxum server probe

[Magyar](README-HU.md)

The probe runs the [Roxum adapter](../../server-roxum/README.md) on
`127.0.0.1:18192`. It advertises a PUT transition that echoes a JSON
string and a decoded query parameter.

Run from the project root with Roc 0.1.0-RC2.

```sh
roc run examples/roxum-server-probe/main.roc
```

In another terminal:

```sh
curl -i http://127.0.0.1:18192/
curl -I -H 'Content-Type: application/Echo+json' 'http://127.0.0.1:18192/echo?value=%C5%91'
curl -i -X PUT -H 'Content-Type: application/Echo+json' -d '"hello"' 'http://127.0.0.1:18192/echo?value=%C5%91'
```
