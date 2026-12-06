# Teljesítménymérések

[English](BENCHMARK.md) · [Projektleírás](README-HU.md)

## Futtatás

Ha a `wrk` elérhető a PATH-on, futtasd a `scripts/benchmark.sh` parancsot. A script egy ideiglenes szerver `GET /` végpontját méri a 18084-es porton, és eldobja a szerver naplóit. A szálak száma, a kapcsolatszám és az időtartam a `-t 4 -c 64 -d 30s` kapcsolókkal vagy a `4 64 30s` három argumentummal adható meg.
A script újrahasználja a `.cache/benchmark/account-server` binárist. Újrafordításhoz töröld ezt a fájlt.

## Mérési feltételek

A mérések AMD Ryzen 5 6600H processzoron futottak, 6 maggal,
12 logikai CPU-val, 12 GiB elérhető RAM-mal és x86-64 Linux 6.18.60
kernellel. A szerverek a 0–7-es, a `wrk` 4.2.0 a 8–11-es
logikai CPU-kon futottak loopback kapcsolaton. A szervernaplók a
`/dev/null`-ba kerültek. Az 1 kapcsolatos tesztet egy, a
64 kapcsolatosat négy kliensszál futtatta. A táblázatok három
3 másodperces futás áteresztőképességének és 99. percentilis
válaszidejének mediánját mutatják.

A Basic Webserver 0.22.0, a Roux 0.7.0 és a Roxum 0.5.0
`--opt=speed` módban készült. A Basic Webserver és a Roux platformfüggetlen
szervermagot és SQLite-t használt. A Basic Webserver futásai és a
Roux Bearer-futásai külön-külön friss szerverfolyamattal indultak.
A többi beállításnál a friss szerverfolyamat 12 másodperc bemelegítést
kapott, majd mindhárom mért futás ugyanazon a folyamaton ment végig.

A Roxum 10 kapcsolatos poolon keresztül érte el a Podmanban futó
PostgreSQL 17-et. A Java/Vert.x és a Quarkus 3.40.1.2 OpenJDK
21.0.12.1-en futott, és memóriában tartotta a számlákat. Az önálló
Vert.x próbafuttató nyolc event loopot használt. Mindkét Java-szerver
induláskor szerializálta az API-leírást. A Quarkus Bearer-próbájához a
tokent a szerveren kívül írtuk alá. Minden számlalistázási próba
32 számlát szolgált ki.

## API-leírás

| Szerver | Végpont | Hitelesítés | Kapcsolatok száma | Másodpercenkénti kérések száma | Válaszidő 99. percentilise |
| --- | --- | --- | ---: | ---: | ---: |
| Basic Webserver | `GET /` | — | 1 | 21 875 | 74 µs |
| Basic Webserver | `GET /` | — | 64 | 81 688 | 1,66 ms |
| Roux | `GET /` | — | 1 | 45 184 | 36 µs |
| Roux | `GET /` | — | 64 | 351 774 | 209 µs |
| Roxum | `GET /` | — | 1 | 35 080 | 39 µs |
| Roxum | `GET /` | — | 64 | 327 576 | 1,26 ms |
| Java/Vert.x | `GET /` | — | 1 | 40 040 | 59 µs |
| Java/Vert.x | `GET /` | — | 64 | 307 629 | 3,10 ms |
| Quarkus | `GET /` | — | 1 | 31 295 | 112 µs |
| Quarkus | `GET /` | — | 64 | 266 110 | 4,08 ms |

## Számlalistázás

| Szerver | Végpont | Hitelesítés | Kapcsolatok száma | Másodpercenkénti kérések száma | Válaszidő 99. percentilise |
| --- | --- | --- | ---: | ---: | ---: |
| Basic Webserver | `GET /auth/account` | Bearer | 1 | 7 740 | 256 µs |
| Basic Webserver | `GET /auth/account` | Bearer | 64 | 21 014 | 5,01 ms |
| Roux | `GET /auth/account` | Basic | 1 | 19 535 | 80 µs |
| Roux | `GET /auth/account` | Basic | 64 | 137 390 | 1,14 ms |
| Roux | `GET /auth/account` | Bearer | 1 | 19 391 | 93 µs |
| Roux | `GET /auth/account` | Bearer | 64 | 136 434 | 1,10 ms |
| Roxum | `GET /auth/account` | Basic | 1 | 4 475 | 344 µs |
| Roxum | `GET /auth/account` | Basic | 64 | 23 478 | 12,30 ms |
| Roxum | `GET /auth/account` | Bearer | 1 | 4 542 | 336 µs |
| Roxum | `GET /auth/account` | Bearer | 64 | 23 613 | 12,25 ms |
| Java/Vert.x | `GET /auth/account` | Basic | 1 | 19 976 | 462 µs |
| Java/Vert.x | `GET /auth/account` | Basic | 64 | 144 777 | 3,25 ms |
| Quarkus | `GET /account` | Basic | 1 | 18 212 | 121 µs |
| Quarkus | `GET /account` | Basic | 64 | 121 496 | 3,63 ms |
| Quarkus | `GET /account` | Bearer | 1 | 9 540 | 347 µs |
| Quarkus | `GET /account` | Bearer | 64 | 44 267 | 4,10 ms |
