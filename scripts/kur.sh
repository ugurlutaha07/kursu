#!/bin/bash
# Kürsü'nün son sürümünü indirir, Uygulamalar klasörüne koyar ve açar.
set -euo pipefail
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
echo "Kürsü indiriliyor"
curl -fsSL https://github.com/ugurlutaha07/kursu/releases/latest/download/Kursu-macOS.zip -o "$TMP/kursu.zip"
ditto -x -k "$TMP/kursu.zip" "$TMP"
codesign --verify --strict "$TMP/Kürsü.app"
rm -rf "/Applications/Kürsü.app"
ditto "$TMP/Kürsü.app" "/Applications/Kürsü.app"
echo "Kuruldu: Uygulamalar klasöründe Kürsü"
open "/Applications/Kürsü.app"
