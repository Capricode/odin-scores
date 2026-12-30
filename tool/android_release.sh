#!/usr/bin/env bash
# Builds the signed Android App Bundle for Google Play.
#
#   tool/android_release.sh <version> <build-number>
#
# The upload keystore and its password come from the shared secret store
# (ah-secret: OPEN_GAME_SCORES_ANDROID_KEYSTORE, base64, and
# OPEN_GAME_SCORES_ANDROID_KEYSTORE_PASSWORD; alias "upload"). They are
# written to a temporary folder only for the build and deleted afterwards.
# Output: build/app/outputs/bundle/release/app-release.aab
set -euo pipefail
version=${1:?version, e.g. 0.1.0}
build=${2:?build number, e.g. 5}
cd "$(dirname "$0")/.."

tmp=$(mktemp -d)
trap 'rm -rf "$tmp" android/key.properties' EXIT
ah-secret exec KS=OPEN_GAME_SCORES_ANDROID_KEYSTORE PW=OPEN_GAME_SCORES_ANDROID_KEYSTORE_PASSWORD -- \
  sh -c 'printf %s "$KS" | base64 -d > "$1/upload.jks" && printf "storeFile=%s\nstorePassword=%s\nkeyAlias=upload\nkeyPassword=%s\n" "$1/upload.jks" "$PW" "$PW" > android/key.properties' _ "$tmp"

flutter build appbundle --release --build-name "$version" --build-number "$build"
ls -la build/app/outputs/bundle/release/app-release.aab
