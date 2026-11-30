# Roc REST/HATEOAS projekt

## Cél és referencia

A munkakönyvtár a `/home/feca/projects/restful`. A `../jrestful` adja a
hálózati szerződést, a `../vrestful` pedig a port felépítésének és a
számlakezelési példának a mintáját. A két referenciaprojektet olvasásra és
interoperabilitási ellenőrzésre használd. Magyarul kommunikálj.

A kiinduló Java-revízió `452d17f`, a V-revízió `cce13a9`. A V-projekt
`tests/fixtures/jrestful-sources.sha256` fájljában felsorolt 53 Java-fájl
ellenőrzőösszege egyezik az aktuális Java-munkakönyvtárban. Az API modellhez
a Java `jrestful-core`, a futó referenciához a Vert.x kliens és szerver,
valamint a klasszikus számlapélda adja a kiindulópontot. A vrestful
`COMPATIBILITY.md` és `scripts/interop.sh` rögzíti a célzott viselkedést.

## Rögzített Roc-környezet

A szerveralkalmazás fejléce:

```roc
app [Context, program] {
    http: "https://github.com/roc-lang/http/releases/download/1.0.0/6ZUwqYhCS8PU9Mo6MF7oV82ET2o7KYb57CLKDq4cq4sS.tar.zst",
    pf: platform "https://github.com/roc-lang/basic-webserver/releases/download/0.22.0/BM2BUXA8mwbcoKPUfRV8cLtsUdnsSBPwjNLPRUJQAQ7Q.tar.zst",
    roc: "nightly-2026-11-15-f25da45",
}
```

A `roc version` a kért nightly-t adja. Mindkét csomag forrása elérhető
a helyi Roc-cache-ben. A platform `main.roc` fájlja szerint az alkalmazás
`init!`, `respond!` és `shutdown!` függvényeket ad át; a kéréskezelő
megkapja a `Context` értékét, és `Server.Outcome` értéket ad vissza.
A platform `Http.send!` kimenő kérést, a `Sqlite` modul tranzakciókat
biztosít. A fordítást és a tényleges hálózati futást külön kell ellenőrizni.

## Hálózati szerződés

- A `GET /` válasza `application/RestAPI+json`. Az API-leírás megőrzi a
  `types.mediaTypes`, `transition`, `context`, `relLink`, `in` és `out`
  mezőket, valamint a Java polimorf típusjelöléseit.
- A Jackson `TypeList` alakjában ugyanabban az objektumban két `type`
  kulcs szerepel, először a típusjelölő, majd az elemtípus objektuma.
  A Java-fixture eredeti bájtjait őrizd meg. Az írást ellenőrizd a Java
  dekóderrel, az olvasást az eredeti fixture-rel. A Roc JSON-dekóder
  ismétlődő kulcsokra adott viselkedését külön próbáld ki.
- A JRestful `Link` formátuma `/path; rel="…"; method="…"; type="…"; accept="…"`.
  A linkeket vessző és szóköz választja el. A kliens az API-leírás és a
  válasz linkjei alapján választ reláció, metódus és médiatípus szerint,
  az eredeti belépési URL mount-prefixét megtartva.
- Támogatott a GET, HEAD, PUT és DELETE. A HEAD az adott műveletet deríti fel,
  üzleti módosítás nélkül, és hiba esetén is üres a törzse. A Content-Type,
  Accept és a válaszstátuszok a V-kompatibilitási szerződést követik.
- A számlapélda médiatípusai és camelCase JSON-mezői maradnak. A `Name` és
  `AccountNumber` JSON-string. A `changeName` kétféle bemeneti típussal
  érhető el. A Basic challenge és a válasz `Authorization` fejlécében
  kapott Bearer token továbbküldése része a kliensszerződésnek.

## Javasolt felépítés és megvalósítási sorrend

1. Fordíts minimális alkalmazást a rögzített fejléccel. Ellenőrizd a HEAD
   válaszokat, a fejlécátadást és a kimenő HTTP-t. Próbáld ki, hogyan
   indítható önállóan a klienspélda a szerverplatform életciklusa mellett.
2. Hozd létre a V-projekt `core/model.v`, `core/wire.v` és `core/link.v`
   megfelelőit. A tiszta Roc-modell, a JSON-kódolás és a Link-feldolgozás
   legyen a platformtól függetlenül ellenőrizhető.
3. A szerver a deklarált átmenetekhez regisztráljon kezelőket, végezze el
   a tárgyalást, és állítsa elő a követhető linkeket. A hitelesítés legyen
   cserélhető. A kliens külön tárolja kapcsolatonként a felfedezett API-t
   és a tokent. Az I/O a platformadaptereken keresztül történjen.
4. A számlapélda fedje le a listázást, létrehozást, lekérést, átnevezést,
   befizetést, levonást és törlést. A platform kéréskezelője nem ad
   vissza új kontextust. A számlaállapot tárolására ezért vizsgáld meg
   a platform SQLite-handle-jét, és az összetartozó írásokhoz használj
   tranzakciót. Ez tervezési javaslat, a futási viselkedés még ellenőrizendő.
5. Futtasd a Roc kliens és szerver közös próbáját, majd a Roc kliens →
   Java szerver és a változatlan Java kliens → Roc szerver próbákat.
   Ellenőrizd az ékezetes adatokat, a jogosultsági hibákat, az elégtelen
   fedezetet és az ismételt törlést. A Java-tesztindítóhoz a vrestful
   `tests/interop` a minta. Dokumentáld az indítást és a mért eredményeket.

Az első szakasz a forráselemzés és ennek a fájlnak az elkészítése.
A fenti megvalósítási és futtatási ellenőrzések későbbi munkák.

## Platformpróba állapota

Az első megvalósítási lépés az `examples/platform-probe/main.roc`.
A kért nightly és a két rögzített csomag használatával a `roc check`,
a `roc build` és mind a négy `roc test` próba sikeres volt. A tesztek
a GET és HEAD válaszobjektumok törzsét ellenőrzik 200 és 404 esetén.

A munkamenet sandboxában a szerver bind és a kliens connect művelete
`Operation not permitted` hibát adott. Emiatt a Link fejléc és a HEAD
törzs tényleges hálózati átvitelét, valamint a kliens sikeres kilépési
útját hálózatot engedő környezetben kell futtatni. A próba binárisa
alapból a helyi 18083-as porton indul. A `RESTFUL_PROBE_URL` változó
megadásakor az `init!` egy kimenő GET-et indít, kiírja a státuszt, majd
kilép. Így a szerverplatform önálló kliensprogramhoz is kipróbálható.

```sh
roc test examples/platform-probe/main.roc
roc build --output=/tmp/restful-platform-probe examples/platform-probe/main.roc
/tmp/restful-platform-probe
```

Másik terminálban:

```sh
curl -i http://127.0.0.1:18083/
curl -I http://127.0.0.1:18083/
curl -I http://127.0.0.1:18083/missing
RESTFUL_PROBE_URL=http://127.0.0.1:18083/ /tmp/restful-platform-probe
```

A sandboxos fordításhoz írható ideiglenes `XDG_CACHE_HOME` kellett.
A két csomagkönyvtárat az eredeti cache-ből az ideiglenes
`roc/packages/` alá másoltuk. A fordító a csomaggyökéren kívülre
mutató szimbolikus linkeket elutasította.

## Közös Roc-csomag

A `core/main.roc` csomag a `Model`, `Wire` és `Link` modulokat adja
a kliensnek és a szervernek. Helyi csomagként a gyökérből
`core: "core/main.roc"` útvonalon vehető fel az alkalmazás fejlécébe.

- `Model` kezeli a típusokat, az átmeneteket és a médiatípus-hivatkozások
  ellenőrzését. A gyökér és a médiatípus-kontextus külön Roc-tag.
- `Wire` a JRestful API-leírás kódolója. Az `OrderedJson` belső olvasó
  sorrendben tartja meg az objektummezőket, így a `TypeList` mindkét
  `type` mezője ellenőrizhető. A beépített típusos `Json.parse` a
  sztringként deklarált ismétlődő mezőnél hibát adott a próbában.
  Az olvasó 128 szintig enged beágyazást, és a `TypeObject.content`
  JSON-részletét megőrzi.
- `Link` a Java sorrendű és formátumú fejlécet kódolja és olvassa.
  A csomag az útvonalat szövegként adja át a kliensnek, az URL feloldása
  a kliens feladata lesz.

A `roc check core/main.roc` és a `roc test core/main.roc` sikeres volt
a rögzített nightly fordítóval, összesen 11 teszttel. A
`core/java-api.json` a V-projekt Java-fixture-jének bájtpontos másolata.
A Roc oda-vissza kódolás bájtpontos. Egy külön natív próbaprogram a
három csomagmodult importálta, majd a Roc által előállított leírást
a referencia JRestful `RestApi` osztálya a Jackson dekóderrel beolvasta.

## Roc HTTP-szerver és -kliens

A `main.roc` a két HTTP-modult a rögzített platformmal és a közös
Roc-csomaggal köti össze. A korábbi demonstrációs szerver a
`127.0.0.1:8000` címen indul. A belépési pont a `status` relációt
hirdette meg. A demonstráció kliensága az API felfedezése után követte ezt
a relációt.

- `server/RestServer.roc` az API átmenetneveihez rendeli az útvonalakat és a
  kezelőket. A kezelők megkapják a hívó által átadott tárolóértéket.
  Az `authenticate!` adapter identitást vagy HTTP-hibaválaszt ad.
  Az `authorize` és a `prepare!` HEAD esetén is lefut a kiválasztott
  útvonalon. Az üzleti `handle!` hívás a nem HEAD műveletekhez tartozik.
- A sikeres válaszok médiatípusa és linkjei a deklarációból származnak.
  A `prepare!` relációhoz kötött query paramétereket adhat vissza.
  A `body_json!` bájtlimit mellett dekódolja az üzleti JSON-adatot.
- `client/RestClient.roc` a `connect!` hívással felfedezi az API-t. A
  `head!`, `get!`, `put!`, `delete!` és a kifejezett
  médiatípusválasztást fogadó `follow!` eredménye az új válaszállapot
  és a frissített session. A következő híváshoz ezt a sessiont add
  tovább, mert az `Authorization` token abban van. A `credentials`
  callback 401 challenge esetén legfeljebb egyszer kap hívást.
  Az üzleti érték dekódolásához használd a `data` függvényt.

```sh
roc check main.roc
roc test main.roc
roc build --output=/tmp/restful-transport main.roc
/tmp/restful-transport
```

A másik terminálból a demonstrációs szerver ellenőrzése:

```sh
curl -i http://127.0.0.1:8000/
curl -I -H 'Accept: application/Status+json' http://127.0.0.1:8000/status
RESTFUL_ENTRY_POINT=http://127.0.0.1:8000 /tmp/restful-transport
```

A típusellenőrzés, a natív fordítás és mind a 18 teszt sikeres volt.
A tesztek lefedik többek között az útvonal és a médiatípus egyeztetését,
a HEAD hibaválasz törzsének elhagyását, a linkek query-kódolását, az
eltérő eredetű cél elutasítását és a mount-prefix megtartását. A natív
demó mindkét futási ága elérte a platform socketműveletét. A bind és a
connect sandboxhibája miatt a teljes HTTP-folyamat és a Java-val való
hálózati interoperabilitás ellenőrzése hátravan. A következő
megvalósítási szakasz a számlapélda és az SQLite-tároló.

## SQLite-alapú számlapélda

Az `examples/account-server/main.roc` indítja a számlaszervert a korábbi `status` demó
helyén. Az `examples/account-core/Accounts.roc` tartalmazza a számlatípusokat és a kilenc
API-átmenetet. Az `examples/account-server/AccountService.roc` regisztrálja a listázást, a
létrehozást, az egyedi lekérést, a törlést, a kétféle átnevezést, a
befizetést és a levonást. A számlák `accountNumber` mezője JSON-string,
így a vezető nullák megmaradnak.

Az `examples/account-server/AccountStore.roc` SQLite-ban tárolja a számlákat. Az olvasás és az azt
követő írás ugyanabban az azonnali tranzakcióban fut. A hibás művelet
visszagörgetése után az előző állapot olvasható. Az azonos névvel és
számlaszámmal megismételt létrehozás a meglévő számlát adja vissza.
A levonás elégtelen fedezetnél 400-at, a hiányzó számla és a létrehozási
ütközés 404-et eredményez a referencia viselkedése szerint.

A példa `admin:xxx` és `user:xxx` Basic adatokat fogad. A Bearer token
véletlen, szerepkörönként külön és a folyamat élettartamáig érvényes.
A `user` listázhat és egyenleget módosíthat, az átnevezéshez és törléshez
`admin` jogosultság kell. Ez a helyi demó hitelesítési adaptere.

```sh
roc test main.roc
roc build --output=/tmp/restful-account-server examples/account-server/main.roc
RESTFUL_DB=/tmp/restful-accounts.sqlite /tmp/restful-account-server
```

A szerver a `127.0.0.1:8000` címen indul. A `RESTFUL_DB` nélkül a
munkakönyvtárban lévő `accounts.sqlite` fájlt használja. Külön terminálból
a klienspélda végigjárja a linkeket, és siker esetén `ROC_CLIENT_OK`
üzenetet ír ki:

```sh
roc run examples/account-client/main.roc
```

A típusellenőrzés és mind a 20 Roc-teszt átment. A külön natív
SQLite-próba hálózat nélkül ellenőrizte a létrehozást, az ismételt
létrehozást és konfliktust, a befizetést, a feltételes és a közvetlen
átnevezést, a fedezethiány utáni változatlan egyenleget, a sikeres
levonást, az adatbázis újranyitását és az ismételt törlést.
Az első futásban a helyi HTTP-próba és a kétirányú Java-próba elakadt,
mert a sandbox a helyi port megnyitását és a csatlakozást tiltotta.

## Interoperabilitási próbafuttató

A `scripts/interop.sh` a változatlan JRestful-forrásokat fordítja le a
`tests/interop` Maven-projektből. Ellenőrzi a referencia ellenőrzőösszegeit,
futtatja a Roc-teszteket, és próbánként külön SQLite-adatbázist és
PKCS12-keystore-t készít. A teljes futás a Java-fixture visszaellenőrzését,
a Roc API Java általi beolvasását, a 200/401/404 HEAD válaszokat,
valamint a Roc → Java, Roc → Roc és Java → Roc számlaműveleteket vizsgálja.
Az eredeti Java `runLongExample()` külön fut a Roc-szerverrel.

A `bash scripts/interop.sh --build-only` sikeres volt a rögzített Roc
nightly, OpenJDK 21 és Maven használatával. A 20 Roc-teszt mellett a Java
Jackson-dekóder beolvasta az eredeti API-fixture-t. A teljes futás mindkét
szerver indításáig eljutott. A Roc bind és a Java socket létrehozása
`Operation not permitted` hibát adott. A naplók a
`.cache/interop.cx0qtq/` könyvtárban vannak.
A futtatási feltételeket a `README.md` foglalja össze.

A sandboxon kívüli futtatás jóváhagyása után a teljes
`bash scripts/interop.sh` sikeresen lefutott. A Java mindkét szerver
API-leírását beolvasta, a 200/401/404 HEAD-válaszok törzse üres volt,
és a Roc → Java, Roc → Roc, Java → Roc, valamint az eredeti Java-példa
→ Roc próbák átmentek. A sikeres futás naplói a
`.cache/interop.D0uFsg/` könyvtárban vannak.

## Csomagszerkezet és dokumentáció

A könyvtári Roc-csomagok a `core/`, `client/`, `server/` és
`transport/` alatt találhatók. A számlamodell az `examples/account-core/`,
a kliens az `examples/account-client/`, a szerver az
`examples/account-server/` alatt található. A gyökérbeli `main.roc`
a szerkesztői importfeloldás csomagaliasait tartalmazza.
A `README.md` angol, a `README-HU.md` magyar nyelvű. Mindegyik
csomagnak és a platformpróbának saját dokumentációpárja van.

Az átrendezés után mind a 20 Roc-teszt és a teljes interoperabilitási
próba ismét átment. A futás naplói a `.cache/interop.GSk30n/` alatt
találhatók.

A Roc nyelvi szerverhez a gyökérbeli `main.roc` fejlécében minden helyi
csomag aliasa szerepel, a tranzitívan használtaké is. Ebben a fejlécben
az útvonalak a projekt gyökeréhez viszonyítottak. A csomagok saját
`main.roc` fájljában az útvonalak a csomag könyvtárához viszonyítottak.
A közvetlenül megnyitott források importjaihoz a szerkesztő munkaterének
gyökere a projekt könyvtára legyen.

A szerver belépési pontja az `examples/account-server/main.roc`. A
számlakliens önálló alkalmazása az `examples/account-client/main.roc`.
A kliens alapértelmezett címe `http://127.0.0.1:8000`, amely a
`RESTFUL_ENTRY_POINT` változóval felülírható. Az interop script a két
alkalmazást külön binárisba fordítja.
