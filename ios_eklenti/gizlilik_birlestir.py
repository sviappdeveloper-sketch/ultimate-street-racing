#!/usr/bin/env python3
"""Birden fazla PrivacyInfo.xcprivacy dosyasini birlestirir: cikti girdi1 girdi2 ..."""
import plistlib, sys

out, ins = sys.argv[1], sys.argv[2:]
m = {"NSPrivacyTracking": False, "NSPrivacyTrackingDomains": [], "NSPrivacyCollectedDataTypes": [],
     "NSPrivacyAccessedAPITypes": []}
api = {}
for p in ins:
    d = plistlib.load(open(p, "rb"))
    m["NSPrivacyTracking"] = m["NSPrivacyTracking"] or bool(d.get("NSPrivacyTracking"))
    for x in d.get("NSPrivacyTrackingDomains", []):
        if x not in m["NSPrivacyTrackingDomains"]:
            m["NSPrivacyTrackingDomains"].append(x)
    for x in d.get("NSPrivacyCollectedDataTypes", []):
        if x not in m["NSPrivacyCollectedDataTypes"]:
            m["NSPrivacyCollectedDataTypes"].append(x)
    for x in d.get("NSPrivacyAccessedAPITypes", []):
        t = x.get("NSPrivacyAccessedAPIType")
        r = api.setdefault(t, [])
        for reason in x.get("NSPrivacyAccessedAPITypeReasons", []):
            if reason not in r:
                r.append(reason)
m["NSPrivacyAccessedAPITypes"] = [{"NSPrivacyAccessedAPIType": t, "NSPrivacyAccessedAPITypeReasons": r}
                                  for t, r in api.items()]
plistlib.dump(m, open(out, "wb"))
print("Gizlilik bildirimi birlestirildi:", len(ins), "dosya,",
      len(m["NSPrivacyCollectedDataTypes"]), "veri turu,", len(m["NSPrivacyAccessedAPITypes"]), "API")
