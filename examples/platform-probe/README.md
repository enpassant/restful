# Roc web server platform probe

[Magyar változat](README-HU.md)

This standalone example exercises inbound requests, outbound HTTP, and the platform lifecycle. By default it listens on `127.0.0.1:18083`. With `RESTFUL_PROBE_URL` set, it sends one GET and prints the HTTP status.

From the project root, run `roc test examples/platform-probe/main.roc` to check GET and HEAD response bodies, or `roc run examples/platform-probe/main.roc` to start the listener. The [main example](../account-server/README.md) uses the same pinned platform.
