# Igazi RESTful rendszer készítése

[English version](README.md)

Ez a projekt a [JRestful számlapéldát](https://github.com/enpassant/jrestful) ülteti át Roc nyelvre. A kiindulópont a REST API és az állapotátmenetek leírása. A szerver hipermédia-linkekben hirdeti meg az elérhető műveleteket, a kliens pedig ezekből választja ki a következő lépést.

## Projektmodulok

### Könyvtármodulok

- **[Core](core/README-HU.md)** – API-k, kontextusok, átmenetek, médiatípusok és a Java-kompatibilis JSON- és Link-formátum.
- **[Közös szerver](server-core/README-HU.md)** – kérésfeldolgozás az adaptertől kapott platformműveletekkel.
- **[Szerver](server/README-HU.md)** – a modell illesztése a Roc webszerver-platformhoz, útvonalválasztás, tartalomegyeztetés, jogosultságvizsgálat és válaszlinkek.
- **[Roux szerver](server-roux/README-HU.md)** – a protokoll kiszolgálása a Roux natív HTTP-típusaival.
- **[Kliens](client/README-HU.md)** – API-felderítés és linkkövetés reláció, metódus és médiatípus alapján.
- **[HTTP-segédfüggvények](transport/README-HU.md)** – az adapterek közös fejléc-, médiatípus- és metóduskezelése.

### Példamodulok

- **[Számlamodell](examples/account-core/README-HU.md)** – a közös számla-API és adattípusok.
- **[Számlakliens](examples/account-client/README-HU.md)** – API-felderítés és a számlaműveletek linkjeinek követése.
- **[Számlaszerver](examples/account-server/README-HU.md)** – az API kiszolgálása és a számlák SQLite-tárolása.
- **[Roux számlaszerver](examples/account-server-roux/README-HU.md)** – a számla-API Roux adapterrel és SQLite-tárolóval.
- **[Platformpróba](examples/platform-probe/README-HU.md)** – a rögzített platform bejövő és kimenő HTTP-felületeinek kipróbálása.

## REST és RESTful definíciója

A REST (Representational State Transfer) elosztott hipermédia-rendszerek architekturális stílusa. RESTful az a rendszer, amelynek komponensei az architekturális megszorítások szerint működnek együtt.

### REST megszorításai

A megszorítások a kliens-szerver szétválasztás, az állapotmentes kommunikáció, a gyorsítótárazhatóság, a réteges felépítés és az egységes interfész. Az igényelt kód opcionális.

#### Egységes interfész

Az egységes interfész azonosítja az erőforrásokat, lehetővé teszi a reprezentációkon keresztüli módosítást, önleíró üzeneteket használ, és hipermédiával vezérli az alkalmazásállapotot.

## REST API tervezése

### Kliens-szerver architektúra

A szerver kezeli a számlaadatokat, és az aktuális reprezentációhoz meghirdeti az elérhető átmeneteket. A kliens a saját navigációs állapotát kezeli és a kapott átmenetek közül választ.

### Állapotmentesség

Minden kérés azonosítja az erőforrást, és tartalmazza a feldolgozásához szükséges információkat, köztük a hitelesítési adatot, amikor szükséges. A szerver az erőforrások állapotát SQLite-ban tárolja. A kliens tartja meg a tokent és az aktuális válasz linkjeit.

### Gyorsítótárazhatóság

A gyorsítótárazást a HTTP-válaszok szabályozzák az erőforrástól és az alkalmazástól függően. A számlapélda az átmeneteket mutatja be, saját gyorsítótár-szabályok nélkül.

### Réteges felépítés

A protokollmodell független a bemeneti és kimeneti műveletektől. A HTTP-adapterek kötik össze a Roc webszerver-platformmal, a számlaszolgáltatás pedig SQLite-ra bízza az adatok tárolását.

### Igényelt kód (opcionális)

A szerver futtatható kód átadásával bővítheti a kliens működését. A számlapélda JSON-reprezentációkat használ.

### Egységes interfész

#### Erőforrások azonosítása

A kliens a belépési pontról indul. A szerver a linkekben adja meg az útvonalat és az erőforrást azonosító query paramétereket. A reprezentációkat a médiatípus jelöli.

#### Erőforrások manipulációja a reprezentációkon keresztül

Egy művelet az átmenetben deklarált reprezentációkat fogadja és adja vissza. A `changeName` reláció például `application/Name+json` és `application/ChangeName+json` bemenettel is működik. Mindkét átmenet kimenete `application/Account+json`.

#### Önleíró üzenetek

A belépési pont válasza `application/RestAPI+json`. Az API-leírás megadja az átmenet kiinduló kontextusát, relációját, metódusát, bemeneti és kimeneti médiatípusát. A HTTP-kérések és -válaszok a `Content-Type` és `Accept` fejlécekkel jelölik a reprezentációt.

#### Hipermédia mint az alkalmazásállapot motorja

A kliens a belépési pontról az `accounts` relációt követi, a számlagyűjtemény válaszából pedig felfedezi a `new` relációt. A létrehozott számla válasza további műveleteket hirdet meg, például a `deposit` és `changeName` relációt. A JRestful Link-szintaxis együtt adja át a célt és az átmenet adatait.

```http
Link: /auth/account; rel="accounts"; method="GET"; type=""; accept="application/List[Account]+json"
```

## Egyéb gondolatok

### Erőforrás-azonosítás

A számlaszám JSON-string, így a vezető nullák megmaradnak. A szerver beleírja a számlaszámot az egyedi számlán végrehajtható műveletek linkjeibe.

### Verziókezelés

Az alkalmazás a deklarált médiatípusok alapján különbözteti meg a reprezentációkat és az átmeneteket. A publikált médiatípus vagy átmenet módosítása a protokollszerződést is érinti.

### HTTP-metódusok

A `GET` reprezentációt kér le. A `HEAD` üres választesttel adja vissza a fejléceket és a linkeket. A példában a létrehozás és a módosítás `PUT`, az eltávolítás `DELETE`.

#### Műveletek viselkedése

A befizetés és a levonás minden sikeres kérésnél módosítja az egyenleget. A `PUT` használata a JRestful-példa szerződését követi. Az ismételt kérés ismét módosíthatja az egyenleget.

### Visszatérési érték

A műveletek JSON-reprezentációt és a következő állapothoz tartozó linkeket adnak. Sikeres létrehozáskor a válasz `201`. A hiányzó számla `404`, az elégtelen fedezet miatti levonás `400` státuszt ad. A hitelesítést és az adattárolást a [számlapélda dokumentációja](examples/account-server/README-HU.md) részletezi.

### Számlakezelési feladat példa

A szükséges Roc-verzió `nightly-2026-11-15-f25da45`. Az alkalmazás a `basic-webserver` 0.22.0 és a `roc-lang/http` 1.0.0 csomagot használja.

```sh
roc test examples/account-server/main.roc
roc test examples/account-client/main.roc
roc build --output=/tmp/restful-account-server examples/account-server/main.roc
RESTFUL_DB=/tmp/restful-accounts.sqlite /tmp/restful-account-server
```

Másik terminálból indítsd a klienst az alapértelmezett címmel.

```sh
roc build --output=/tmp/restful-account-client examples/account-client/main.roc
/tmp/restful-account-client
```

Másik szerverhez a kliens futtatásakor állítsd be a `RESTFUL_ENTRY_POINT` változót.

A kliens listáz, számlát hoz létre, befizet és levon, mindkét formában átnevez, majd törli a számlát. A sikeres futást a `ROC_CLIENT_OK` üzenet jelzi.

### Navigáció a szerkesztőben

A projekt gyökerét nyisd meg munkaterületként, és a rögzített nightly `roc experimental-lsp` parancsát használd. A gyökérbeli `main.roc` minden helyi csomag aliasát deklarálja, így a nyelvi szerver közvetlenül megnyitott forrásfájlokban is feloldja az importokat.
A Roux kód külön munkaterületet használ. A pontos gyökérkönyvtárakat és a fordítóverziót a [Roux példa útmutatója](examples/account-server-roux/README-HU.md#szerkesztői-importfeloldás) adja meg.

### Teljesítménymérés

Ha a `wrk` elérhető a PATH-on, futtasd a `scripts/benchmark.sh` parancsot. A script egy ideiglenes szerver `GET /` végpontját méri a 18084-es porton, és eldobja a szerver naplóit. A szálak száma, a kapcsolatszám és az időtartam a `-t 4 -c 64 -d 30s` kapcsolókkal vagy a `4 64 30s` három argumentummal adható meg.
A script újrahasználja a `.cache/benchmark/account-server` binárist. Újrafordításhoz töröld ezt a fájlt.

#### Basic Webserver és Roux összehasonlítása

A mérőgép AMD Ryzen 5 6600H processzorral, 6 maggal és 12 logikai CPU-val
rendelkezett. Az operációs rendszer 12 GiB RAM-ot látott. A mérés x86-64
architektúrán, Linux 6.18.60 kernellel futott.

A Basic Webserver 0.22.0 és a Roux 0.7.0 a saját rögzített fordítójával,
`--opt=speed` módban készült. A szerver a 0–7-es, a `wrk` 4.2.0 a
8–11-es logikai CPU-kon futott ugyanazon a gépen, loopback kapcsolaton.
A szerverek kimenete a `/dev/null`-ba került. Minden cella három,
egyenként 3 másodperces, frissen indított szerverfolyamattal végzett
futás mediánja. Az 1 kapcsolatos mérés 1, a 64 kapcsolatos 4 kliensszálat
használt. Az API-válaszok bájtra egyeztek, és Bearer hitelesítéssel
mindkét szerver ugyanazt a 32 SQLite-számlát listázta.

| Végpont | Kapcsolatok száma | Basic Webserver<br>Másodpercenkénti kérések száma | Roux<br>Másodpercenkénti kérések száma | Basic Webserver<br>Válaszidő 99. percentilise | Roux<br>Válaszidő 99. percentilise |
| --- | ---: | ---: | ---: | ---: | ---: |
| `GET /` | 1 | 21 671 | 46 297 | 82 µs | 41 µs |
| `GET /` | 64 | 80 686 | 351 019 | 1,85 ms | 0,30 ms |
| `GET /auth/account` | 1 | 8 055 | 19 500 | 215 µs | 94 µs |
| `GET /auth/account` | 64 | 21 076 | 138 012 | 5,06 ms | 1,14 ms |

A Roux 2,1–6,5-szer annyi kérést szolgált ki másodpercenként. A Basic
mind a hat 64 kapcsolatos futás után időtúllépést adott az ellenőrző
kérésre, miközben a folyamat még futott. A Roux mind a hat esetben
HTTP 200-at adott. A Basic 64 kapcsolatos értékei a mérési ablakban
elért áteresztőképességet mutatják. Az időtúllépés oka ismeretlen.

### Interoperabilitás

A script a változatlan JRestful-forrásokat fordítja le. A rögzített Roc fordító mellett JDK 21, Maven, Bash és curl szükséges.

```sh
bash scripts/interop.sh
bash scripts/interop.sh --build-only
```

A teljes próba a helyi 8000-es és 18082-es portot használja. A Roc → Java, Roc → Roc és Java → Roc műveleteket, valamint az eredeti Java számlapéldát ellenőrzi. A Java-port a `JAVA_PORT` változóval állítható. Ha a JRestful könyvtára eltér a `../jrestful` útvonaltól, add meg argumentumként. A naplók és az ideiglenes tesztadatok a `.cache/interop.*` könyvtárba kerülnek.

Az élő Roc- és V-szerver belépési válaszának törzse bájtra egyezett. A Java ugyanazokat az átmeneteket és médiatípusokat hirdette meg, a számlamezőkhöz és a skalár típusokhoz korábbi leíró szövegeket adott. A Java-fixture minden `TypeList` objektumban megőrzi mindkét `type` kulcsot.

A licenc és a forrásmegjelölés a [LICENSE](LICENSE) és a [NOTICE](NOTICE) fájlban található.
