# Benchmarks

[Magyar](BENCHMARK-HU.md) · [Project README](README.md)

## Running the benchmark

Run `scripts/benchmark.sh` with `wrk` on PATH. It measures `GET /` on a temporary server on port 18084 and discards the server logs. Set threads, connections, and duration with `-t 4 -c 64 -d 30s` or pass all three as `4 64 30s`.
The script reuses `.cache/benchmark/account-server`. Remove that binary to rebuild.

## Basic Webserver and Roux with the platform-independent server core

Both servers used the platform-independent server core.

The test machine ran x86-64 Linux 6.18.60 on an AMD Ryzen 5 6600H
with 6 cores, 12 logical CPUs, and 12 GiB of OS-visible RAM.

Both servers were built with `--opt=speed` using their pinned compilers
(Basic Webserver 0.22.0 and Roux 0.7.0). The server ran on logical CPUs
0–7 and `wrk` 4.2.0 on CPUs 8–11 of the same machine over loopback.
Server output went to `/dev/null`. Each cell is the median of three
3-second runs, each with a fresh server process. The 1-connection runs
used 1 client thread, and the 64-connection runs used 4. The account-list workload used 32 SQLite accounts and Bearer
authentication.

| Endpoint | Number of connections | Basic Webserver<br>Requests per second | Roux<br>Requests per second | Basic Webserver<br>99th-percentile response time | Roux<br>99th-percentile response time | Roux / Basic Webserver<br>Throughput ratio |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `GET /` | 1 | 21,875 | 45,131 | 74 µs | 37 µs | 2.06× |
| `GET /` | 64 | 81,688 | 353,335 | 1.66 ms | 258 µs | 4.33× |
| `GET /auth/account` | 1 | 7,740 | 19,391 | 256 µs | 93 µs | 2.51× |
| `GET /auth/account` | 64 | 21,014 | 136,434 | 5.01 ms | 1.10 ms | 6.49× |

## Roux compared with Java/Vert.x

The speed-optimized Roux binary was measured against the JRestful
Java/Vert.x reference server running OpenJDK 21.0.10 on the same machine
with the same CPU allocation. For each server and workload, 12 seconds
of warm-up preceded three measured 3-second runs on the same process.
The table reports the median throughput and 99th-percentile response
time across the three runs. All 24 measured runs completed without
socket or HTTP status errors reported by `wrk`.

Both servers returned the same 32 accounts using Basic authentication
on each request. Roux read from SQLite, and the Java example read from
memory. The entry points advertised the same transitions and media
types, with differences in descriptive text. The figures describe how
the two complete example servers perform.

| Endpoint | Number of connections | Java/Vert.x<br>Requests per second | Roux<br>Requests per second | Java/Vert.x<br>99th-percentile response time | Roux<br>99th-percentile response time | Roux / Java/Vert.x<br>Throughput ratio |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `GET /` | 1 | 26,604 | 45,184 | 76 µs | 36 µs | 1.70× |
| `GET /` | 64 | 42,858 | 351,774 | 2.14 ms | 209 µs | 8.21× |
| `GET /auth/account` | 1 | 22,986 | 19,535 | 83 µs | 80 µs | 0.85× |
| `GET /auth/account` | 64 | 34,582 | 137,390 | 2.59 ms | 1.14 ms | 3.97× |

## Roxum with PostgreSQL

The Roxum 0.5.0 account server was built with Roc 0.1.0-RC2 and
`--opt=speed`. PostgreSQL 17 ran in Podman with a connection pool
limit of 10 in the app. Roxum and PostgreSQL ran on logical CPUs 0–7
and `wrk` 4.2.0 on CPUs 8–11 of the Ryzen 5 6600H machine above.
Server output went to `/dev/null`. The 1-connection load used one
client thread and the 64-connection load used four.

Each workload started a fresh Roxum process. A 12-second warm-up
preceded three measured 3-second runs on that process. The table
reports median throughput and median 99th-percentile response time.
`wrk` reported zero socket or HTTP status errors across all 18
measured runs. Account listing used the same 32 accounts as the
earlier measurements, with separate Basic and Bearer runs.

| Endpoint | Authentication | Number of connections | Roxum<br>Requests per second | Roxum<br>99th-percentile response time |
| --- | --- | ---: | ---: | ---: |
| `GET /` | None | 1 | 35,080 | 39 µs |
| `GET /` | None | 64 | 327,576 | 1.26 ms |
| `GET /auth/account` | Basic | 1 | 4,475 | 344 µs |
| `GET /auth/account` | Basic | 64 | 23,478 | 12.30 ms |
| `GET /auth/account` | Bearer | 1 | 4,542 | 336 µs |
| `GET /auth/account` | Bearer | 64 | 23,613 | 12.25 ms |

### Comparison with earlier measurements

The figures are requests per second. The Java/Vert.x figures and the
Roux figures measured alongside them used Basic authentication. The
Basic Webserver and Roux comparison used Bearer authentication and
a fresh process per run. Account listing measures the full request
path, including the PostgreSQL connection for Roxum, SQLite reads for
the two earlier Roc servers, and in-memory reads for the Java example.
Serving `GET /` requires no account-table read on any of the servers.

| Endpoint | Authentication | Number of connections | Basic Webserver | Roux from the Basic Webserver comparison | Java/Vert.x | Roux from the Java/Vert.x comparison | Roxum with PostgreSQL |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `GET /` | None | 1 | 21,875 | 45,131 | 26,604 | 45,184 | 35,080 |
| `GET /` | None | 64 | 81,688 | 353,335 | 42,858 | 351,774 | 327,576 |
| `GET /auth/account` | Basic | 1 | — | — | 22,986 | 19,535 | 4,475 |
| `GET /auth/account` | Basic | 64 | — | — | 34,582 | 137,390 | 23,478 |
| `GET /auth/account` | Bearer | 1 | 7,740 | 19,391 | — | — | 4,542 |
| `GET /auth/account` | Bearer | 64 | 21,014 | 136,434 | — | — | 23,613 |
