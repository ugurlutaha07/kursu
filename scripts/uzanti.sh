#!/bin/bash
# Tarayıcı uzantısını dist/uzanti klasörüne kurar ve dist/paket/Kursu-Uzanti.zip olarak paketler.
set -euo pipefail
cd "$(dirname "$0")/.."
O=dist/uzanti; rm -rf "$O"; mkdir -p "$O" dist/paket
cp uzanti/* web/*.css web/*.js "$O/"
sed 's#</head>#<link rel="icon" href="icon-32.png"><style>\#embed{position:fixed;border:0;background:\#000;z-index:4}</style></head>#' web/index.html > "$O/index.html"
cp build/icon-win-256.png "$O/icon.png"
for s in 16 32 48 128; do cp "build/icon-$s.png" "$O/"; done
rm -f dist/paket/Kursu-Uzanti.zip; (cd "$O" && zip -qr -X ../paket/Kursu-Uzanti.zip .)
echo dist/paket/Kursu-Uzanti.zip
