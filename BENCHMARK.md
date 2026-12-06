# Benchmarks

[Magyar](BENCHMARK-HU.md) · [Project README](README.md)

## Running the benchmark

Run `scripts/benchmark.sh` with `wrk` on PATH. It measures `GET /` on a temporary server on port 18084 and discards the server logs. Set threads, connections, and duration with `-t 4 -c 64 -d 30s` or pass all three as `4 64 30s`.
The script reuses `.cache/benchmark/account-server`. Remove that binary to rebuild.

## Test setup

The measurements ran on an AMD Ryzen 5 6600H with 6 cores, 12 logical
CPUs, 12 GiB of OS-visible RAM, and x86-64 Linux 6.18.60. The servers
ran on logical CPUs 0–7 and `wrk` 4.2.0 on CPUs 8–11 over loopback.
Server output went to `/dev/null`. The client used one thread for one
connection and four threads for 64 connections. The tables report
median throughput and median 99th-percentile response time across
three 3-second runs.

Basic Webserver 0.22.0, Roux 0.7.0, and Roxum 0.5.0 were built with
`--opt=speed`. Basic Webserver and Roux used the platform-independent
server core and SQLite. The Basic Webserver measurements and the Roux
Bearer measurements started a fresh server process for each run. For
the other configurations, a fresh process warmed up for 12 seconds
and then served all three measured runs.

Roxum used a 10-connection pool to access PostgreSQL 17 in Podman.
Java/Vert.x and Quarkus 3.40.1.2 ran on OpenJDK 21.0.12.1 and kept
accounts in memory. The standalone Vert.x harness used eight event
loops. Both Java servers serialized their API description at startup.
The Quarkus Bearer test used a token signed outside the server.
Every account-list test served 32 accounts.

## API description

| Server | Endpoint | Authentication | Number of connections | Requests per second | 99th-percentile response time |
| --- | --- | --- | ---: | ---: | ---: |
| Basic Webserver | `GET /` | — | 1 | 21,875 | 74 µs |
| Basic Webserver | `GET /` | — | 64 | 81,688 | 1.66 ms |
| Roux | `GET /` | — | 1 | 45,184 | 36 µs |
| Roux | `GET /` | — | 64 | 351,774 | 209 µs |
| Roxum | `GET /` | — | 1 | 35,080 | 39 µs |
| Roxum | `GET /` | — | 64 | 327,576 | 1.26 ms |
| Java/Vert.x | `GET /` | — | 1 | 40,040 | 59 µs |
| Java/Vert.x | `GET /` | — | 64 | 307,629 | 3.10 ms |
| Quarkus | `GET /` | — | 1 | 31,295 | 112 µs |
| Quarkus | `GET /` | — | 64 | 266,110 | 4.08 ms |

## Account listing

| Server | Endpoint | Authentication | Number of connections | Requests per second | 99th-percentile response time |
| --- | --- | --- | ---: | ---: | ---: |
| Basic Webserver | `GET /auth/account` | Bearer | 1 | 7,740 | 256 µs |
| Basic Webserver | `GET /auth/account` | Bearer | 64 | 21,014 | 5.01 ms |
| Roux | `GET /auth/account` | Basic | 1 | 19,535 | 80 µs |
| Roux | `GET /auth/account` | Basic | 64 | 137,390 | 1.14 ms |
| Roux | `GET /auth/account` | Bearer | 1 | 19,391 | 93 µs |
| Roux | `GET /auth/account` | Bearer | 64 | 136,434 | 1.10 ms |
| Roxum | `GET /auth/account` | Basic | 1 | 4,475 | 344 µs |
| Roxum | `GET /auth/account` | Basic | 64 | 23,478 | 12.30 ms |
| Roxum | `GET /auth/account` | Bearer | 1 | 4,542 | 336 µs |
| Roxum | `GET /auth/account` | Bearer | 64 | 23,613 | 12.25 ms |
| Java/Vert.x | `GET /auth/account` | Basic | 1 | 19,976 | 462 µs |
| Java/Vert.x | `GET /auth/account` | Basic | 64 | 144,777 | 3.25 ms |
| Quarkus | `GET /account` | Basic | 1 | 18,212 | 121 µs |
| Quarkus | `GET /account` | Basic | 64 | 121,496 | 3.63 ms |
| Quarkus | `GET /account` | Bearer | 1 | 9,540 | 347 µs |
| Quarkus | `GET /account` | Bearer | 64 | 44,267 | 4.10 ms |
