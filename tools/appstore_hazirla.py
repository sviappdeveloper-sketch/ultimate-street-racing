#!/usr/bin/env python3
"""App Store mağaza sayfasını API ile hazırlar (incelemeye GÖNDERMEZ).
Metinler: magaza/appstore-metinleri.json, görseller: magaza/appstore/*.jpg
Ortam: ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_P8, BUILD_NO (eklenecek derleme numarası)"""
import hashlib, json, os, re, time, urllib.error, urllib.parse, urllib.request, glob
import jwt

BUNDLE = "com.sviapp.ultimatestreetracing"
API = "https://api.appstoreconnect.apple.com"
T = json.load(open("magaza/appstore-metinleri.json"))
BUILD_NO = os.environ.get("BUILD_NO", "4")
problems = []


def token():
    now = int(time.time())
    return jwt.encode({"iss": os.environ["ASC_ISSUER_ID"], "iat": now, "exp": now + 1000, "aud": "appstoreconnect-v1"},
                      os.environ["ASC_KEY_P8"], algorithm="ES256", headers={"kid": os.environ["ASC_KEY_ID"], "typ": "JWT"})


def call(method, path, body=None, quiet=False):
    url = path if path.startswith("http") else API + (path if path.startswith("/v") else "/v1" + path)
    req = urllib.request.Request(url, method=method, data=json.dumps(body).encode() if body is not None else None,
                                 headers={"Authorization": "Bearer " + token(), "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req) as r:
            raw = r.read()
            return json.loads(raw) if raw else {}
    except urllib.error.HTTPError as e:
        msg = e.read().decode(errors="replace")
        e.body = msg
        try:
            e.errs = json.loads(msg).get("errors", [])
        except Exception:
            e.errs = []
        if not quiet:
            print(f"HATA {method} {url.split('?')[0].replace(API, '')} -> {e.code} " +
                  "; ".join((x.get('detail') or x.get('title') or '') for x in e.errs)[:400])
        raise


def step(name, fn):
    try:
        fn()
        print("TAMAM:", name)
    except Exception as ex:
        problems.append(name)
        print("SORUN:", name, "-", str(ex)[:200])


def patch_tolerant(type_, id_, path, attrs):
    """Bilinmeyen alan hatası gelirse o alanları çıkarıp yeniden dener."""
    attrs = dict(attrs)
    for _ in range(8):
        try:
            return call("PATCH", path, {"data": {"type": type_, "id": id_, "attributes": attrs}})
        except urllib.error.HTTPError as e:
            bad = set()
            for x in e.errs:
                ptr = (x.get("source") or {}).get("pointer", "")
                m = re.search(r"/data/attributes/(\w+)", ptr)
                if m:
                    bad.add(m.group(1))
            if not bad:
                raise
            print("  çıkarılan alanlar:", sorted(bad))
            for b in bad:
                attrs.pop(b, None)
    raise RuntimeError("alanlar ayarlanamadi")


app = call("GET", f"/apps?filter[bundleId]={BUNDLE}")["data"][0]
APP = app["id"]
print("Uygulama:", app["attributes"]["name"], "| birincil dil:", app["attributes"].get("primaryLocale"))
LOCALE = app["attributes"].get("primaryLocale") or "tr"

infos = call("GET", f"/apps/{APP}/appInfos")["data"]
info = next((i for i in infos if i["attributes"].get("appStoreState") in ("PREPARE_FOR_SUBMISSION", "DEVELOPER_REJECTED", None)
             or i["attributes"].get("state") in ("PREPARE_FOR_SUBMISSION",)), infos[0])
INFO = info["id"]


def kategori():
    call("PATCH", f"/appInfos/{INFO}", {"data": {"type": "appInfos", "id": INFO, "relationships": {
        "primaryCategory": {"data": {"type": "appCategories", "id": "GAMES"}},
        "primarySubcategoryOne": {"data": {"type": "appCategories", "id": "GAMES_RACING"}}}}})


def bilgi_metinleri():
    locs = call("GET", f"/appInfos/{INFO}/appInfoLocalizations")["data"]
    loc = next((l for l in locs if l["attributes"]["locale"].lower().startswith("tr")), locs[0])
    patch_tolerant("appInfoLocalizations", loc["id"], f"/appInfoLocalizations/{loc['id']}",
                   {"name": T["name"], "subtitle": T["subtitle"], "privacyPolicyUrl": T["privacyPolicyUrl"]})


def yas():
    d = call("GET", f"/appInfos/{INFO}/ageRatingDeclaration")["data"]
    attrs = {
        "alcoholTobaccoOrDrugUseOrReferences": "NONE", "contests": "NONE", "gamblingSimulated": "NONE",
        "horrorOrFearThemes": "NONE", "matureOrSuggestiveThemes": "NONE", "medicalOrTreatmentInformation": "NONE",
        "profanityOrCrudeHumor": "NONE", "sexualContentGraphicAndNudity": "NONE", "sexualContentOrNudity": "NONE",
        "violenceCartoonOrFantasy": "INFREQUENT_OR_MILD", "violenceRealistic": "NONE",
        "violenceRealisticProlongedGraphicOrSadistic": "NONE", "gunsOrOtherWeapons": "NONE",
        "gambling": False, "unrestrictedWebAccess": False, "lootBox": False, "advertising": True,
        "ageAssurance": False, "healthOrWellnessTopics": False, "messagingAndChat": True,
        "parentalControls": False, "userGeneratedContent": True, "socialMedia": False,
    }
    patch_tolerant("ageRatingDeclarations", d["id"], f"/ageRatingDeclarations/{d['id']}", attrs)


vers = call("GET", f"/apps/{APP}/appStoreVersions?filter[platform]=IOS&limit=10")["data"]
ver = next((v for v in vers if v["attributes"].get("appStoreState") in ("PREPARE_FOR_SUBMISSION", "DEVELOPER_REJECTED",
                                                                          "REJECTED", "METADATA_REJECTED")), None)
if ver is None:
    ver = call("POST", "/appStoreVersions", {"data": {"type": "appStoreVersions", "attributes": {
        "platform": "IOS", "versionString": T["versionString"]},
        "relationships": {"app": {"data": {"type": "apps", "id": APP}}}}})["data"]
VER = ver["id"]
print("Sürüm:", ver["attributes"].get("versionString"), ver["attributes"].get("appStoreState"))


def surum():
    patch_tolerant("appStoreVersions", VER, f"/appStoreVersions/{VER}",
                   {"versionString": T["versionString"], "copyright": T["copyright"], "releaseType": "AFTER_APPROVAL"})


def derleme():
    bs = call("GET", f"/builds?filter[app]={APP}&filter[version]={BUILD_NO}&limit=5")["data"]
    b = next(x for x in bs if x["attributes"].get("processingState") == "VALID")
    call("PATCH", f"/appStoreVersions/{VER}/relationships/build", {"data": {"type": "builds", "id": b["id"]}})
    print("  derleme bağlandı:", BUILD_NO)


def surum_metinleri():
    locs = call("GET", f"/appStoreVersions/{VER}/appStoreVersionLocalizations")["data"]
    loc = next((l for l in locs if l["attributes"]["locale"].lower().startswith("tr")), locs[0])
    global VLOC
    VLOC = loc["id"]
    patch_tolerant("appStoreVersionLocalizations", VLOC, f"/appStoreVersionLocalizations/{VLOC}",
                   {"description": T["description"], "keywords": T["keywords"], "promotionalText": T["promotionalText"],
                    "supportUrl": T["supportUrl"], "marketingUrl": T["marketingUrl"]})


def inceleme_bilgisi():
    attrs = {"contactFirstName": "Seyfullah", "contactLastName": "Sivi", "contactEmail": "iletisim@sviapp.com",
             "contactPhone": os.environ.get("INCELEME_TEL", ""),
             "demoAccountRequired": False, "notes": T["reviewNotes"]}
    try:
        d = call("GET", f"/appStoreVersions/{VER}/appStoreReviewDetail", quiet=True)["data"]
    except urllib.error.HTTPError:
        d = None
    if d:
        patch_tolerant("appStoreReviewDetails", d["id"], f"/appStoreReviewDetails/{d['id']}", attrs)
    else:
        call("POST", "/appStoreReviewDetails", {"data": {"type": "appStoreReviewDetails", "attributes": attrs,
             "relationships": {"appStoreVersion": {"data": {"type": "appStoreVersions", "id": VER}}}}})


def gorseller():
    sets = call("GET", f"/appStoreVersionLocalizations/{VLOC}/appScreenshotSets")["data"]
    for disp, prefix in (("APP_IPHONE_67", "iphone67"), ("APP_IPAD_PRO_3GEN_129", "ipad129")):
        s = next((x for x in sets if x["attributes"]["screenshotDisplayType"] == disp), None)
        if s is None:
            s = call("POST", "/appScreenshotSets", {"data": {"type": "appScreenshotSets",
                 "attributes": {"screenshotDisplayType": disp},
                 "relationships": {"appStoreVersionLocalization": {"data": {"type": "appStoreVersionLocalizations", "id": VLOC}}}}})["data"]
        for old in call("GET", f"/appScreenshotSets/{s['id']}/appScreenshots")["data"]:
            call("DELETE", f"/appScreenshots/{old['id']}")
        files = sorted(glob.glob(f"magaza/appstore/{prefix}-*.jpg"))
        for f in files:
            data = open(f, "rb").read()
            sc = call("POST", "/appScreenshots", {"data": {"type": "appScreenshots",
                 "attributes": {"fileName": os.path.basename(f), "fileSize": len(data)},
                 "relationships": {"appScreenshotSet": {"data": {"type": "appScreenshotSets", "id": s["id"]}}}}})["data"]
            for op in sc["attributes"]["uploadOperations"]:
                chunk = data[op["offset"]: op["offset"] + op["length"]]
                h = {x["name"]: x["value"] for x in op.get("requestHeaders", [])}
                urllib.request.urlopen(urllib.request.Request(op["url"], data=chunk, method=op["method"], headers=h))
            call("PATCH", f"/appScreenshots/{sc['id']}", {"data": {"type": "appScreenshots", "id": sc["id"],
                 "attributes": {"uploaded": True, "sourceFileChecksum": hashlib.md5(data).hexdigest()}}})
        print(f"  {disp}: {len(files)} görsel yüklendi")


def fiyat():
    try:
        call("GET", f"/apps/{APP}/appPriceSchedule", quiet=True)
        cur = call("GET", f"/appPriceSchedules/{APP}/manualPrices?include=appPricePoint", quiet=True)
        if cur.get("data"):
            print("  fiyat zaten ayarlı")
            return
    except urllib.error.HTTPError:
        pass
    pp = call("GET", f"/apps/{APP}/appPricePoints?filter[territory]=USA&limit=200")["data"]
    free = next(p for p in pp if float(p["attributes"]["customerPrice"]) == 0.0)
    call("POST", "/appPriceSchedules", {"data": {"type": "appPriceSchedules", "relationships": {
        "app": {"data": {"type": "apps", "id": APP}},
        "baseTerritory": {"data": {"type": "territories", "id": "USA"}},
        "manualPrices": {"data": [{"type": "appPrices", "id": "${p0}"}]}}},
        "included": [{"type": "appPrices", "id": "${p0}", "attributes": {"startDate": None},
                      "relationships": {"appPricePoint": {"data": {"type": "appPricePoints", "id": free["id"]}}}}]})


def ulkeler():
    try:
        call("GET", f"/apps/{APP}/appAvailabilityV2", quiet=True)
        print("  ülkeler zaten ayarlı")
        return
    except urllib.error.HTTPError:
        pass
    terr = call("GET", "/territories?limit=200")["data"]
    ids = [f"${{t{i}}}" for i in range(len(terr))]
    call("POST", "/v2/appAvailabilities", {"data": {"type": "appAvailabilities",
        "attributes": {"availableInNewTerritories": True},
        "relationships": {"app": {"data": {"type": "apps", "id": APP}},
                          "territoryAvailabilities": {"data": [{"type": "territoryAvailabilities", "id": x} for x in ids]}}},
        "included": [{"type": "territoryAvailabilities", "id": ids[i], "attributes": {"available": True},
                      "relationships": {"territory": {"data": {"type": "territories", "id": t["id"]}}}}
                     for i, t in enumerate(terr)]})
    print(f"  {len(terr)} ülke açıldı")


VLOC = None
ONLY = [x for x in os.environ.get("ADIMLAR", "").split(",") if x]
_step = step
def step(name, fn):
    if ONLY and fn.__name__ not in ONLY:
        return
    _step(name, fn)
step("Kategori (Oyun > Yarış)", kategori)
step("Ad, alt başlık, gizlilik adresi", bilgi_metinleri)
step("Yaş derecelendirmesi", yas)
step("Sürüm 1.1.1, telif, onaydan sonra yayın", surum)
step("Derlemeyi sürüme bağla", derleme)
step("Açıklama, anahtar kelimeler, destek adresi", surum_metinleri)
if VLOC:
    step("Ekran görüntüleri", gorseller)
step("İnceleme notu ve iletişim", inceleme_bilgisi)
step("Fiyat: ücretsiz", fiyat)
step("Ülkeler: hepsi", ulkeler)
print("SORUNLU ADIMLAR:", problems or "yok")
