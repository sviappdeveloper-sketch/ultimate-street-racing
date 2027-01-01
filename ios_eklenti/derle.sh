#!/bin/bash
# iOS reklam eklentisini GitHub Mac sunucusunda derler ve res://ios_ads/ altina koyar.
# Cikti: ios_ads/UsrAds.xcframework, ios_ads/usr_ads.gdextension
#        $RUNNER_TEMP/iosads/bundles.txt (Xcode projesine eklenecek kaynak paketleri)
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/.." && pwd)
W="${RUNNER_TEMP:-/tmp}/iosads"
rm -rf "$W"; mkdir -p "$W"; cd "$W"

echo "== Google Mobile Ads SDK"
curl -sSfL -o sdk.zip https://dl.google.com/googleadmobadssdk/googlemobileadssdkios.zip
unzip -qo sdk.zip -d sdk
GAD=$(find sdk -type d -name GoogleMobileAds.xcframework | head -1)
UMP=$(find sdk -type d -name UserMessagingPlatform.xcframework | head -1)
test -n "$GAD" && test -n "$UMP"
dev_slice() { find "$1" -mindepth 1 -maxdepth 1 -type d -name 'ios-arm64*' ! -name '*simulator*' | head -1; }
GADS=$(dev_slice "$GAD"); UMPS=$(dev_slice "$UMP")
echo "GAD: $GADS"; echo "UMP: $UMPS"
GADBIN="$GADS/GoogleMobileAds.framework/GoogleMobileAds"
UMPBIN="$UMPS/UserMessagingPlatform.framework/UserMessagingPlatform"
file "$GADBIN" "$UMPBIN"
STATIC=0
if file "$GADBIN" | grep -q "ar archive"; then STATIC=1; fi
echo "STATIC=$STATIC"

echo "== godot-cpp"
git clone -q --depth 1 -b godot-4.5-stable https://github.com/godotengine/godot-cpp || \
  git clone -q --depth 1 -b 4.5 https://github.com/godotengine/godot-cpp
python3 -m pip install --quiet --break-system-packages scons 2>/dev/null || python3 -m pip install --quiet scons
(cd godot-cpp && scons platform=ios arch=arm64 target=template_release ios_min_version=15.0 -j"$(sysctl -n hw.ncpu)" >/tmp/scons.txt 2>&1) || { tail -40 /tmp/scons.txt; exit 1; }
LIB=$(ls godot-cpp/bin/libgodot-cpp.ios.template_release.arm64*.a | head -1)
echo "LIB: $LIB"

echo "== derle"
SDK=$(xcrun --sdk iphoneos --show-sdk-path)
FL=(-arch arm64 -isysroot "$SDK" -miphoneos-version-min=15.0)
# Reklam SDK'sinin icinde Swift kodu var: Swift uyumluluk kitapliklari ve sistemdeki Swift calisma zamani.
TC=$(dirname "$(dirname "$(xcrun --find swiftc)")")
SWIFT=(-L "$TC/lib/swift/iphoneos" -L "$SDK/usr/lib/swift" -Wl,-rpath,/usr/lib/swift)
ls "$TC/lib/swift/iphoneos" | grep -i compatibility || true
xcrun clang++ "${FL[@]}" -std=c++17 -fobjc-arc -fPIC -O2 -DNDEBUG -DIOS_ENABLED \
  -I godot-cpp/include -I godot-cpp/gen/include -I godot-cpp/gdextension \
  -F "$GADS" -F "$UMPS" -c "$HERE/usr_ads.mm" -o usr_ads.o
SYS=(-framework Foundation -framework UIKit -framework AdSupport -framework AudioToolbox -framework AVFoundation
     -framework CFNetwork -framework CoreGraphics -framework CoreMedia -framework CoreTelephony -framework CoreVideo
     -framework JavaScriptCore -framework MediaPlayer -framework MessageUI -framework MobileCoreServices
     -framework QuartzCore -framework SafariServices -framework Security -framework StoreKit
     -framework SystemConfiguration -framework WebKit -weak_framework AppTrackingTransparency
     -weak_framework AdServices -lz -lsqlite3)
if [ "$STATIC" = 1 ]; then
  xcrun clang++ "${FL[@]}" -dynamiclib -install_name @rpath/libusr_ads.dylib -o libusr_ads.dylib \
    usr_ads.o "$LIB" -ObjC "$GADBIN" "$UMPBIN" "${SWIFT[@]}" "${SYS[@]}"
  : > bundles.txt
  for F in "$GADS/GoogleMobileAds.framework" "$UMPS/UserMessagingPlatform.framework"; do
    find "$F" -type d -name '*.bundle' >> bundles.txt || true
  done
  echo "Kaynak paketleri:"; cat bundles.txt
  # Statik baglanan SDK'larin gizlilik bildirimlerini tek dosyada birlestir (eklenti cercevesine konur).
  find "$GAD" "$UMP" -name PrivacyInfo.xcprivacy | grep -v simulator | tee manifests.txt
  python3 "$HERE/gizlilik_birlestir.py" "$W/PrivacyInfo.xcprivacy" $(cat manifests.txt)
else
  xcrun clang++ "${FL[@]}" -dynamiclib -install_name @rpath/libusr_ads.dylib -o libusr_ads.dylib \
    usr_ads.o "$LIB" -F "$GADS" -F "$UMPS" -framework GoogleMobileAds -framework UserMessagingPlatform \
    -Wl,-rpath,@executable_path/Frameworks "${SWIFT[@]}" "${SYS[@]}"
  : > bundles.txt
fi
xcodebuild -create-xcframework -library libusr_ads.dylib -output UsrAds.xcframework >/dev/null

echo "== projeye koy"
D="$ROOT/ios_ads"; rm -rf "$D"; mkdir -p "$D"
cp -R UsrAds.xcframework "$D/"
DEPS=""
if [ "$STATIC" = 0 ]; then
  cp -R "$GAD" "$UMP" "$D/"
  DEPS='"res://ios_ads/GoogleMobileAds.xcframework": "", "res://ios_ads/UserMessagingPlatform.xcframework": ""'
fi
cat > "$D/usr_ads.gdextension" <<EOG
[configuration]
entry_symbol = "usr_ads_init"
compatibility_minimum = "4.5"

[libraries]
ios.release = "res://ios_ads/UsrAds.xcframework"
ios.debug = "res://ios_ads/UsrAds.xcframework"

[dependencies]
ios.release = { $DEPS }
ios.debug = { $DEPS }
EOG
cat "$D/usr_ads.gdextension"
cp bundles.txt "$W/bundles.txt" 2>/dev/null || true
echo "Eklenti hazir."
