"""Reklam eklentisini Godot'un Android derleme şablonuna (android/build) yerleştirir. CI çağırır.
Kullanım: python3 android_eklenti/kur.py <AdMob uygulama kimliği>"""
import os, re, shutil, sys
A = "android/build"
app_id = sys.argv[1]
d = f"{A}/src/main/java/com/sviapp/usr"
if not os.path.isdir(f"{A}/src/main"):
    d = f"{A}/src/com/sviapp/usr"
os.makedirs(d, exist_ok=True)
shutil.copy("android_eklenti/AdsPlugin.java", d)
g = open(f"{A}/build.gradle").read()
dep = '    implementation "com.google.android.gms:play-services-ads:25.6.0"\n    implementation "com.google.android.ump:user-messaging-platform:4.0.0"\n'
if "play-services-ads" not in g:
    g, n = re.subn(r"(?m)^dependencies \{\n", lambda m: m.group(0) + dep, g, count=1)
    assert n == 1, "dependencies bloğu yok"
    open(f"{A}/build.gradle", "w").write(g)
m = next(p for p in (f"{A}/AndroidManifest.xml", f"{A}/src/main/AndroidManifest.xml") if os.path.exists(p))
x = open(m).read()
if "UsrAds" not in x:
    meta = f'''        <meta-data android:name="org.godotengine.plugin.v2.UsrAds" android:value="com.sviapp.usr.AdsPlugin" />
        <meta-data android:name="com.google.android.gms.ads.APPLICATION_ID" android:value="{app_id}" />
'''
    assert "</application>" in x
    x = x.replace("</application>", meta + "    </application>")
    open(m, "w").write(x)
print("eklenti yerleşti:", d, m)
