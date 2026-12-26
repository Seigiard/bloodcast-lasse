#!/usr/bin/env bash
# Build the signed macOS downloads and the update feed into dist/release.
set -euo pipefail
cd "$(dirname "$0")/../.."
version=${BLOODCAST_VERSION:?Set BLOODCAST_VERSION, such as 0.1.0}
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "Use a version like 0.1.0, not $version." >&2; exit 1; }
[[ -n "${SPARKLE_ED_PRIVATE_KEY:-}" ]] || { echo "Missing SPARKLE_ED_PRIVATE_KEY." >&2; exit 1; }

sparkle=2.11.1
sparkle_sha=d1ab0b72bb04127d1bc3c530a65521a69399149c772d18937e4b5a18a73ade98
app=dist/Bloodcast.app
out=dist/release
name=Bloodcast-macos-arm64

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
fetch() {
    curl -fsSL --retry 3 -o "$work/$1.tar.xz" "$2"
    echo "$3  $work/$1.tar.xz" | shasum -a 256 -c -
    mkdir "$work/$1"
    tar -xf "$work/$1.tar.xz" -C "$work/$1"
}
fetch sparkle "https://github.com/sparkle-project/Sparkle/releases/download/$sparkle/Sparkle-$sparkle.tar.xz" "$sparkle_sha"

./mac-app
# Node and esbuild are most of the size and only extensions need them, so the
# app downloads them the first time something does. See bridge/runtime.sh.
rm "$app/Contents/Resources/node-path"
rm -r "$app/Contents/Resources/bridge/node_modules/@esbuild"
mkdir -p "$app/Contents/Frameworks" "$app/Contents/Resources/licenses"
ditto "$work/sparkle/Sparkle.framework" "$app/Contents/Frameworks/Sparkle.framework"
# Only sandboxed apps use Sparkle's XPC services, and only Xcode uses its headers.
for part in XPCServices Headers PrivateHeaders Modules; do
    rm -rf "$app/Contents/Frameworks/Sparkle.framework/$part" "$app/Contents/Frameworks/Sparkle.framework/Versions/B/$part"
done
find "$app/Contents/Frameworks" -type f -print0 | while IFS= read -r -d '' file; do
    if lipo -archs "$file" 2>/dev/null | grep -q x86_64; then lipo "$file" -thin arm64 -output "$file.arm64" && mv "$file.arm64" "$file"; fi
done
cp "$work/sparkle/LICENSE" "$app/Contents/Resources/licenses/Sparkle.txt"
./scripts/macos/sign.sh "$app"
mkdir "$work/extensions" "$work/storage"
"$app/Contents/Resources/bridge/runtime.sh" "$work/runtime"
echo '{"op":"list"}' | "$work"/runtime/*/bin/node "$app/Contents/Resources/bridge/host.cjs" "$work/extensions" "$work/storage" > "$work/reply"
grep -q '"items"' "$work/reply" || { echo "The extension host didn't answer." >&2; exit 1; }

rm -rf "$out"
mkdir -p "$out" "$work/dmg"
ditto "$app" "$work/dmg/Bloodcast.app"
ln -s /Applications "$work/dmg/Applications"
hdiutil create -volname Bloodcast -srcfolder "$work/dmg" -format ULMO "$out/$name.dmg"
args=(--sign "$APPLE_SIGN_IDENTITY" --timestamp)
[[ -z "${APPLE_SIGNING_KEYCHAIN:-}" ]] || args+=(--keychain "$APPLE_SIGNING_KEYCHAIN")
codesign "${args[@]}" "$out/$name.dmg"
./scripts/macos/notarize.sh "$out/$name.dmg"

ditto -c -k --keepParent "$app" "$out/$name.zip"
signature=$(printf '%s' "$SPARKLE_ED_PRIVATE_KEY" | "$work/sparkle/bin/sign_update" --ed-key-file - -p "$out/$name.zip")
python3 scripts/macos/appcast.py "$version" "$out/$name.zip" "$signature" > "$out/appcast.xml"
xmllint --noout "$out/appcast.xml"
(cd "$out" && shasum -a 256 "$name.dmg" "$name.zip" > SHA256SUMS.txt)
echo "Built Bloodcast $version in $out"
