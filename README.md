# Building a Truly RESTful System

[Magyar változat](README-HU.md)

This project ports the [JRestful account example](https://github.com/enpassant/jrestful) to Roc. It starts with the REST API and its state transitions. The server publishes the available operations as hypermedia links, and the client discovers its next action by following those links.

## Project modules

### Library modules

- **[Core](core/README.md)** defines APIs, contexts, transitions, media types, and the Java-compatible JSON and Link formats.
- **[Server core](server-core/README.md)** dispatches requests with platform operations supplied by the adapter.
- **[Server](server/README.md)** connects the model to the Roc web server platform. It selects routes, negotiates representations, applies authorization, and adds links.
- **[Roux server](server-roux/README.md)** serves the same protocol through Roux’s native HTTP types.
- **[Client](client/README.md)** discovers the API and follows links by relation, method, and media type.
- **[Transport](transport/README.md)** shares HTTP header, media type, and method handling between the adapters.

### Example modules

- **[Account core](examples/account-core/README.md)** defines the shared account API and data types.
- **[Account client](examples/account-client/README.md)** discovers the API and follows links through an account workflow.
- **[Account server](examples/account-server/README.md)** serves the account API and persists records in SQLite.
- **[Roux account server](examples/account-server-roux/README.md)** runs the account API with the Roux adapter and SQLite store.
- **[Platform probe](examples/platform-probe/README.md)** exercises the pinned platform's inbound and outbound HTTP interfaces.

## Definitions of REST and RESTful

Representational State Transfer (REST) is an architectural style for distributed hypermedia systems. A RESTful system applies the constraints of the style to interactions between components.

### REST constraints

The constraints are client-server separation, stateless interactions, cacheability, a layered system, and a uniform interface. Code on demand is optional.

#### Uniform interface

A uniform interface identifies resources, manipulates them through representations, makes messages self-descriptive, and uses hypermedia to drive application state.

## Designing a REST API

### Client-server architecture

The server owns the account data and decides which transitions to advertise from each representation. The client owns its navigation state and chooses among the advertised transitions.

### Statelessness

Each request identifies the resource and carries the information needed to process it, including authorization when required. The server persists resource state in SQLite. The client holds its token and the response links from the current state.

### Cacheability

Cache behavior belongs to the HTTP response and depends on the resource and application. This account example focuses on transitions and supplies no application-specific cache policy.

### Layered system

The protocol model is independent of I/O. The HTTP adapters connect it to the Roc web server platform, while the account service delegates persistence to SQLite.

### Code on demand

The optional constraint allows a server to extend a client at runtime by supplying executable code. This example uses JSON representations throughout.

### Uniform interface

#### Identification of resources

The client starts at the entry point. The server supplies the paths and any resource-identifying query parameters in its links. Both the server and the client use media types to identify representations.

#### Manipulation through representations

An operation consumes and returns representations described by its transition. For example, the same `changeName` relation accepts either `application/Name+json` or `application/ChangeName+json`, and both operations return `application/Account+json`.

#### Self-descriptive messages

The entry point returns `application/RestAPI+json`. The API description includes the transition's source context, relation, method, input media type, and output media type. HTTP requests and responses use `Content-Type` and `Accept` to carry the representation contract.

#### Hypermedia as the engine of application state

The client follows the `accounts` relation from the entry point, then discovers `new` from the account collection. A created account advertises further operations such as `deposit` and `changeName`. The JRestful Link syntax carries the target and the transition metadata.

```http
Link: /auth/account; rel="accounts"; method="GET"; type=""; accept="application/List[Account]+json"
```

## Additional considerations

### Resource identification

The account number is a JSON string, which preserves leading zeros. The server includes it in links for operations that act on a specific account.

### Versioning

The application distinguishes representations and transitions by their declared media types. A change to a published media type or transition must be considered part of the protocol contract.

### HTTP methods

`GET` retrieves a representation. `HEAD` discovers headers and links with an empty response body. The example uses `PUT` for creation and updates and `DELETE` for removal.

#### Operation semantics

Deposits and withdrawals change the balance on each successful request. Their use of `PUT` follows the JRestful example's contract. Repeating either operation can change the balance again.

### Return values

Resource operations return a JSON representation and links for the next state. Creation returns `201`. Missing accounts return `404`, and an attempted overdraft returns `400`. For more on authentication and persistence, see the [account example](examples/account-server/README.md).

### Account management example

Use Roc `nightly-2026-11-15-f25da45`. The app pins `basic-webserver` 0.22.0 and `roc-lang/http` 1.0.0.

```sh
roc test examples/account-server/main.roc
roc test examples/account-client/main.roc
roc build --output=/tmp/restful-account-server examples/account-server/main.roc
RESTFUL_DB=/tmp/restful-accounts.sqlite /tmp/restful-account-server
```

In a second terminal, run the client against the default listener.

```sh
roc build --output=/tmp/restful-account-client examples/account-client/main.roc
/tmp/restful-account-client
```

Set `RESTFUL_ENTRY_POINT` when running the client to use a different server URL.

The client lists accounts, creates one, deposits and withdraws, tries both rename representations, and deletes the account. A successful run prints `ROC_CLIENT_OK`.

### Editor navigation

Open the project root as the editor workspace and use `roc experimental-lsp` from the pinned nightly. The root `main.roc` declares every local package alias so the language server can resolve imports in files opened directly.
Roux code uses a separate workspace. See the [Roux example guide](examples/account-server-roux/README.md#editor-import-resolution) for the workspace roots and compiler version.

### Benchmark

Run `scripts/benchmark.sh` with `wrk` on PATH. It measures `GET /` on a temporary server on port 18084 and discards the server logs. Set threads, connections, and duration with `-t 4 -c 64 -d 30s` or pass all three as `4 64 30s`.
The script reuses `.cache/benchmark/account-server`. Remove that binary to rebuild.

#### Basic Webserver compared with Roux

Test machine: AMD Ryzen 5 6600H, 6 cores and 12 logical CPUs, 12 GiB of
OS-visible RAM, x86-64 Linux 6.18.60.

Both servers were built with `--opt=speed` using their pinned compilers
(Basic Webserver 0.22.0 and Roux 0.7.0). The server ran on logical CPUs
0–7 and `wrk` 4.2.0 on CPUs 8–11 of the same machine over loopback.
Server output went to `/dev/null`. Each cell is the median of three
3-second runs, each with a fresh server process. The 1-connection runs
used 1 client thread, and the 64-connection runs used 4. Both servers
returned identical API bytes and listed the same 32 SQLite accounts
when called with Bearer authentication.

| Endpoint | Number of connections | Basic Webserver<br>Requests per second | Roux<br>Requests per second | Basic Webserver<br>99th-percentile response time | Roux<br>99th-percentile response time |
| --- | ---: | ---: | ---: | ---: | ---: |
| `GET /` | 1 | 21,671 | 46,297 | 82 µs | 41 µs |
| `GET /` | 64 | 80,686 | 351,019 | 1.85 ms | 0.30 ms |
| `GET /auth/account` | 1 | 8,055 | 19,500 | 215 µs | 94 µs |
| `GET /auth/account` | 64 | 21,076 | 138,012 | 5.06 ms | 1.14 ms |

Roux served 2.1–6.5 times as many requests per second. After each of the
six 64-connection runs, the Basic process was still running but its health
check timed out. Roux returned HTTP 200 after all six runs. The Basic
figures at 64 connections describe throughput during the measured
window. The cause of the timeouts was undetermined.

### Interoperability

The script builds the unchanged JRestful reference sources. It needs JDK 21, Maven, Bash, curl, and the pinned Roc compiler.

```sh
bash scripts/interop.sh
bash scripts/interop.sh --build-only
```

The full check uses local ports 8000 and 18082 and exercises Roc → Java, Roc → Roc, and Java → Roc, including the original Java account example. Set `JAVA_PORT` to change the Java test port. Pass the JRestful checkout path as an argument if it differs from `../jrestful`. Logs and temporary test data are under `.cache/interop.*`.

The live Roc and V entry-point bodies matched byte for byte. The Java entry point exposed the same transitions and media types, with older descriptive strings for the account fields and scalar types. The Java fixture retains both `type` keys in each `TypeList` object.

See [LICENSE](LICENSE) and [NOTICE](NOTICE) for attribution and licensing.
