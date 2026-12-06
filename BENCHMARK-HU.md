# Teljesítménymérések

[English](BENCHMARK.md) · [Projektleírás](README-HU.md)

## Futtatás

Ha a `wrk` elérhető a PATH-on, futtasd a `scripts/benchmark.sh` parancsot. A script egy ideiglenes szerver `GET /` végpontját méri a 18084-es porton, és eldobja a szerver naplóit. A szálak száma, a kapcsolatszám és az időtartam a `-t 4 -c 64 -d 30s` kapcsolókkal vagy a `4 64 30s` három argumentummal adható meg.
A script újrahasználja a `.cache/benchmark/account-server` binárist. Újrafordításhoz töröld ezt a fájlt.

## Basic Webserver és Roux a platformfüggetlen szervermaggal

Mindkét szerver a platformfüggetlen szervermagot használta.

A mérőgép AMD Ryzen 5 6600H processzorral, 6 maggal és 12 logikai CPU-val
rendelkezett. Az operációs rendszer 12 GiB RAM-ot látott. A mérés x86-64
architektúrán, Linux 6.18.60 kernellel futott.

A Basic Webserver 0.22.0 és a Roux 0.7.0 a saját rögzített fordítójával,
`--opt=speed` módban készült. A szerver a 0–7-es, a `wrk` 4.2.0 a
8–11-es logikai CPU-kon futott ugyanazon a gépen, loopback kapcsolaton.
A szerverek kimenete a `/dev/null`-ba került. Minden cella három,
egyenként 3 másodperces, frissen indított szerverfolyamattal végzett
futás mediánja. Az 1 kapcsolatos mérés 1, a 64 kapcsolatos 4 kliensszálat
használt. A számlalistázási mérés 32 SQLite-számlát és Bearer hitelesítést
használt.

| Végpont | Kapcsolatok száma | Basic Webserver<br>Másodpercenkénti kérések száma | Roux<br>Másodpercenkénti kérések száma | Basic Webserver<br>Válaszidő 99. percentilise | Roux<br>Válaszidő 99. percentilise | Roux / Basic Webserver<br>Áteresztőképesség aránya |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `GET /` | 1 | 21 875 | 45 131 | 74 µs | 37 µs | 2,06× |
| `GET /` | 64 | 81 688 | 353 335 | 1,66 ms | 258 µs | 4,33× |
| `GET /auth/account` | 1 | 7 740 | 19 391 | 256 µs | 93 µs | 2,51× |
| `GET /auth/account` | 64 | 21 014 | 136 434 | 5,01 ms | 1,10 ms | 6,49× |

## Roux és Java/Vert.x

A sebességre optimalizált Roux binárist a JRestful Java/Vert.x
referenciaszerverével mértük össze OpenJDK 21.0.10 alatt, ugyanazon a
gépen, azonos CPU-kiosztással. Szerverenként és terhelési beállításonként
12 másodperc bemelegítést három 3 másodperces mért futás követett ugyanazon
a folyamaton. A táblázat a három futás áteresztőképességének és
99. percentilis válaszidejének mediánját mutatja. A `wrk` a 24 mért
futás egyikében sem jelzett socket- vagy HTTP-státuszhibát.

Mindkét szerver ugyanazt a 32 számlát adta vissza kérésenkénti Basic
hitelesítéssel. A Roux SQLite-ból, a Java-példa memóriából olvasott.
A belépési pont válaszai ugyanazokat az átmeneteket és médiatípusokat
hirdették meg, a leíró szövegek eltértek. A mérés a két teljes
példaszerver viselkedését mutatja.

| Végpont | Kapcsolatok száma | Java/Vert.x<br>Másodpercenkénti kérések száma | Roux<br>Másodpercenkénti kérések száma | Java/Vert.x<br>Válaszidő 99. percentilise | Roux<br>Válaszidő 99. percentilise | Roux / Java/Vert.x<br>Áteresztőképesség aránya |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `GET /` | 1 | 26 604 | 45 184 | 76 µs | 36 µs | 1,70× |
| `GET /` | 64 | 42 858 | 351 774 | 2,14 ms | 209 µs | 8,21× |
| `GET /auth/account` | 1 | 22 986 | 19 535 | 83 µs | 80 µs | 0,85× |
| `GET /auth/account` | 64 | 34 582 | 137 390 | 2,59 ms | 1,14 ms | 3,97× |

## Roxum és PostgreSQL

A Roxum 0.5.0 számlaszervert Roc 0.1.0-RC2-vel, `--opt=speed` módban
fordítottuk. A PostgreSQL 17 Podman-konténerben futott, a kapcsolatpool
felső határa 10 volt. A Roxum és a PostgreSQL a 0–7-es, a `wrk` 4.2.0
a 8–11-es logikai CPU-kon futott a fenti Ryzen 5 6600H gépen. A szerver
kimenete a `/dev/null`-ba került. Az 1 kapcsolatos terhelést egy, a
64 kapcsolatosat négy kliensszál adta.

Beállításonként egy friss Roxum folyamatot 12 másodpercig melegítettünk
be, majd ugyanazon a folyamaton három 3 másodperces futást mértünk.
A táblázat az áteresztőképesség és a 99. percentilis válaszidő mediánját
mutatja. Mind a 18 mért futás során hibamentes volt a `wrk` socket- és
HTTP-státuszellenőrzése. A számlalistázás a korábbi mérések 32 számláját
használta, külön Basic és Bearer futásokkal.

| Végpont | Hitelesítés | Kapcsolatok száma | Roxum<br>Másodpercenkénti kérések száma | Roxum<br>Válaszidő 99. percentilise |
| --- | --- | ---: | ---: | ---: |
| `GET /` | Nincs | 1 | 35 080 | 39 µs |
| `GET /` | Nincs | 64 | 327 576 | 1,26 ms |
| `GET /auth/account` | Basic | 1 | 4 475 | 344 µs |
| `GET /auth/account` | Basic | 64 | 23 478 | 12,30 ms |
| `GET /auth/account` | Bearer | 1 | 4 542 | 336 µs |
| `GET /auth/account` | Bearer | 64 | 23 613 | 12,25 ms |

### Összevetés a korábbi mérésekkel

Az értékek a másodpercenként kiszolgált kérések számát mutatják. A
Java/Vert.x oszlophoz és a mellette mért Roux-értékhez a Basic mérés
tartozik. A Basic Webserver és a vele mért Roux Bearer hitelesítést és
futásonként friss folyamatot használt. A számlalistázás a teljes
kiszolgálási utat méri, beleértve a PostgreSQL-kapcsolatot a Roxumnál,
az SQLite-olvasást a két korábbi Roc szervernél és a memóriából
olvasást a Java-példánál. A `GET /` kiszolgálásához egyik szerver sem
olvassa a számlatáblát.

| Végpont | Hitelesítés | Kapcsolatok száma | Basic Webserver | Roux a Basic Webserver méréséből | Java/Vert.x | Roux a Java/Vert.x méréséből | Roxum és PostgreSQL |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `GET /` | Nincs | 1 | 21 875 | 45 131 | 26 604 | 45 184 | 35 080 |
| `GET /` | Nincs | 64 | 81 688 | 353 335 | 42 858 | 351 774 | 327 576 |
| `GET /auth/account` | Basic | 1 | — | — | 22 986 | 19 535 | 4 475 |
| `GET /auth/account` | Basic | 64 | — | — | 34 582 | 137 390 | 23 478 |
| `GET /auth/account` | Bearer | 1 | 7 740 | 19 391 | — | — | 4 542 |
| `GET /auth/account` | Bearer | 64 | 21 014 | 136 434 | — | — | 23 613 |
