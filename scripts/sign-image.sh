#!/usr/bin/env bash
# Describes and signs a release's disk image, so the Mac app can check what it
# downloads. The release workflows run it just before publishing.
#
#   BTW_SIGNING_KEY="$(cat key.pem)" scripts/sign-image.sh dist/btw-factory.tar.gz
#
# Writes btw-factory.json (version, file name, size, SHA-256) next to the image,
# and btw-factory.json.sig, the Ed25519 signature of those exact bytes. It stops
# if the key isn't the one the app was built to trust. Needs OpenSSL 3.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
image="${1:?usage: sign-image.sh <btw-factory.tar.gz>}"
die() { echo "sign-image: $*" >&2; exit 1; }

[[ $image == *.tar.gz && -f $image ]] || die "there's no .tar.gz at $image"
[[ -n "${BTW_SIGNING_KEY:-}" ]] || die "BTW_SIGNING_KEY isn't set (see the README, Signing disk images)"

trusted="$(sed -n 's/^let releasePublicKey = "\(.*\)"$/\1/p' "$root/app/Sources/btw/ReleaseKey.swift")"
[[ -n $trusted && $trusted != REPLACE-* ]] || die "put your public key in app/Sources/btw/ReleaseKey.swift first"

umask 077
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
printf '%s\n' "$BTW_SIGNING_KEY" >"$work/key.pem"
unset BTW_SIGNING_KEY
openssl pkey -in "$work/key.pem" -pubout -outform DER -out "$work/pub.der" 2>/dev/null ||
  die "BTW_SIGNING_KEY isn't a private key in PEM form"
# The last 32 bytes of the DER form are the raw key.
[[ "$(tail -c 32 "$work/pub.der" | openssl base64 -A)" == "$trusted" ]] ||
  die "BTW_SIGNING_KEY doesn't belong to the public key in app/Sources/btw/ReleaseKey.swift"

version="$(grep -A1 CFBundleShortVersionString "$root/app/Info.plist" | sed -n 's/.*<string>\(.*\)<\/string>.*/\1/p')"
[[ $version =~ ^[0-9A-Za-z.-]+$ ]] || die "can't read the version in app/Info.plist"
size="$(wc -c <"$image" | tr -d ' ')"
sha256="$(openssl dgst -sha256 -r "$image" | cut -d' ' -f1)"
printf '{"version":"%s","file":"%s","size":%s,"sha256":"%s"}\n' \
  "$version" "$(basename "$image")" "$size" "$sha256" >"$work/manifest"

openssl pkeyutl -sign -rawin -inkey "$work/key.pem" -in "$work/manifest" -out "$work/sig"
openssl pkeyutl -verify -rawin -pubin -keyform DER -inkey "$work/pub.der" \
  -in "$work/manifest" -sigfile "$work/sig" >/dev/null || die "the new signature doesn't verify"

out="${image%.tar.gz}.json"
install -m644 "$work/manifest" "$out"
install -m644 "$work/sig" "$out.sig"
echo "signed $(basename "$image") for v$version: $out, $out.sig"
