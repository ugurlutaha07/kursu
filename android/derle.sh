#!/bin/bash
# Android Studio kurmadan APK derler. Gereken: Java 17+ ve python3. Araçlar Google Maven ve Maven Central'dan iner.
set -euo pipefail
cd "$(dirname "$0")"
VERSION="${VERSION:-2.2.0}"; CODE="${CODE:-20200}"
T="${KURSU_ARAC:-$PWD/.araclar}"; B="$PWD/.derleme"; OUT="$PWD/../dist/paket/Kursu-Android.apk"
G=https://dl.google.com/dl/android/maven2; C=https://repo1.maven.org/maven2
JDK="${JAVA_HOME:-$(java -XshowSettings:properties -version 2>&1 | sed -n 's/^ *java.home = //p')}"
mkdir -p "$T" "$(dirname "$OUT")"; rm -rf "$B"; mkdir -p "$B/sinif" "$B/dex" "$B/assets/app"
get() { [ -s "$T/$1" ] || { curl -fsSL --retry 3 -o "$T/$1.tmp" "$2" && mv "$T/$1.tmp" "$T/$1"; }; }
case "$(uname)" in Darwin) A=osx;; Linux) A=linux;; *) A=windows;; esac
get aapt2.jar "$G/com/android/tools/build/aapt2/9.5.3-16666295/aapt2-9.5.3-16666295-$A.jar" &
get r8.jar "$G/com/android/tools/r8/9.6.3/r8-9.6.3.jar" &
get apksig.jar "$G/com/android/tools/build/apksig/9.5.3/apksig-9.5.3.jar" &
get android.jar "$C/org/robolectric/android-all/16-robolectric-13921718/android-all-16-robolectric-13921718.jar" &
wait
[ -x "$T/aapt2" ] || (cd "$T" && unzip -oq aapt2.jar aapt2 && chmod +x aapt2)

# Ortak arayüz
cp ../web/*.html ../web/*.css ../web/*.js host.js "$B/assets/app/"; cp ../build/icon-win-256.png "$B/assets/app/icon.png"
"$T/aapt2" compile --dir res -o "$B/res.zip"
"$T/aapt2" link -o "$B/bos.apk" -I "$T/android.jar" --manifest AndroidManifest.xml -A "$B/assets" --java "$B/gen" \
  --min-sdk-version 26 --target-sdk-version 36 --version-code "$CODE" --version-name "$VERSION" "$B/res.zip"
javac -nowarn -Xlint:-options --release 17 -encoding UTF-8 -cp "$T/android.jar" -d "$B/sinif" $(find src "$B/gen" -name '*.java') 2>&1 | grep -v '^Note:' || true
[ -f "$B/sinif/io/github/ugurlutaha07/kursu/MainActivity.class" ]
java -cp "$T/r8.jar" com.android.tools.r8.D8 --release --min-api 26 --lib "$JDK" --lib "$T/android.jar" --output "$B/dex" $(find "$B/sinif" -name '*.class')
python3 hizala.py "$B/bos.apk" "$B/dex/classes.dex" "$B/hizali.apk"

# İmza anahtarı bir kez üretilir. Güncellemelerin kurulabilmesi için imza klasörü saklanmalı; depoya girmez.
K=imza/kursu.p12
if [ ! -f "$K" ]; then mkdir -p imza; chmod 700 imza; openssl rand -hex 24 > imza/parola; chmod 600 imza/parola
  keytool -genkeypair -keystore "$K" -storetype PKCS12 -storepass:file imza/parola -alias kursu -keyalg RSA -keysize 3072 -validity 12000 -dname "CN=Taha Ugurlu, O=Kursu"; fi
javac -nowarn -cp "$T/apksig.jar" -d "$B/imza" Imzala.java
java -cp "$T/apksig.jar:$B/imza" Imzala "$K" imza/parola "$B/hizali.apk" "$OUT"
echo "$OUT"
