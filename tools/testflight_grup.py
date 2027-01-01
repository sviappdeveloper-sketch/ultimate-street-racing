#!/usr/bin/env python3
"""TestFlight ic test grubu: "Ic Test" grubunu acar (tum derlemeler), App Store Connect kullanicilarini ekler.
Depo herkese acik oldugu icin e-posta adresleri kayda yazilmaz, yalniz sayilar yazilir.
Ortam: ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_P8"""
import json, os, time, urllib.error, urllib.parse, urllib.request
import jwt

BUNDLE = "com.sviapp.ultimatestreetracing"
GROUP = "Ic Test"
API = "https://api.appstoreconnect.apple.com/v1"


def token():
    now = int(time.time())
    return jwt.encode({"iss": os.environ["ASC_ISSUER_ID"], "iat": now, "exp": now + 1000, "aud": "appstoreconnect-v1"},
                      os.environ["ASC_KEY_P8"], algorithm="ES256", headers={"kid": os.environ["ASC_KEY_ID"], "typ": "JWT"})


def call(method, path, body=None):
    req = urllib.request.Request(API + path, method=method, data=json.dumps(body).encode() if body is not None else None,
                                 headers={"Authorization": "Bearer " + token(), "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req) as r:
            raw = r.read()
            return json.loads(raw) if raw else {}
    except urllib.error.HTTPError as e:
        msg = e.read().decode(errors="replace")
        e.body = msg
        detail = ""
        try:
            detail = "; ".join(x.get("detail", "") for x in json.loads(msg).get("errors", []))
        except Exception:
            pass
        print(f"HATA {method} {path.split('?')[0]} -> {e.code} {detail[:200]}")
        raise


app = call("GET", f"/apps?filter[bundleId]={BUNDLE}")["data"][0]
app_id = app["id"]
print("Uygulama:", app["attributes"]["name"])

groups = call("GET", f"/apps/{app_id}/betaGroups?limit=50")["data"]
g = next((x for x in groups if x["attributes"].get("isInternalGroup") and x["attributes"]["name"] == GROUP), None)
if g is None:
    g = call("POST", "/betaGroups", {"data": {"type": "betaGroups",
        "attributes": {"name": GROUP, "isInternalGroup": True, "hasAccessToAllBuilds": True},
        "relationships": {"app": {"data": {"type": "apps", "id": app_id}}}}})["data"]
    print("Ic test grubu acildi:", GROUP)
else:
    print("Ic test grubu zaten var:", GROUP)

users = call("GET", "/users?limit=50")["data"]
print("App Store Connect kullanici sayisi:", len(users))
added = 0
for u in users:
    a = u["attributes"]
    email = a.get("username") or a.get("email")
    if not email:
        continue
    try:
        call("POST", "/betaTesters", {"data": {"type": "betaTesters",
            "attributes": {"email": email, "firstName": a.get("firstName") or "", "lastName": a.get("lastName") or ""},
            "relationships": {"betaGroups": {"data": [{"type": "betaGroups", "id": g["id"]}]}}}})
        added += 1
    except urllib.error.HTTPError as e:
        if e.code != 409:
            continue
        found = call("GET", f"/betaTesters?filter[email]={urllib.parse.quote(email)}")["data"]
        if found:
            try:
                call("POST", f"/betaGroups/{g['id']}/relationships/betaTesters",
                     {"data": [{"type": "betaTesters", "id": found[0]["id"]}]})
                added += 1
            except urllib.error.HTTPError:
                pass
print("Gruba eklenen kisi sayisi:", added)

builds = call("GET", f"/builds?filter[app]={app_id}&sort=-uploadedDate&limit=5")["data"]
for b in builds:
    at = b["attributes"]
    print("Derleme", at.get("version"), "durum:", at.get("processingState"), "suresi dolmus:", at.get("expired"))
