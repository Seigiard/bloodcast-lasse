#!/usr/bin/env bash
# Build the signed macOS downloads and the update feed into dist/release.
set -euo pipefail
cd "$(dirname "$0")/../.."
version=${BLOODCAST_VERSION:?Set BLOODCAST_VERSION, such as 0.1.0}
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "Use a version like 0.1.0, not $version." >&2; exit 1; }
[[ -n "${SPARKLE_ED_PRIVATE_KEY:-}" ]] || { echo "Missing SPARKLE_ED_PRIVATE_KEY." >&2; exit 1; }

node=26.15.1
node_sha=6c0bb15defe2f5ce840456c1fbb47a9e53a5783ae6a6da0014b73bb81f0d2d20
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
fetch node "https://nodejs.org/dist/v$node/node-v$node-darwin-arm64.tar.xz" "$node_sha"
fetch sparkle "https://github.com/sparkle-project/Sparkle/releases/download/$sparkle/Sparkle-$sparkle.tar.xz" "$sparkle_sha"

./mac-app
rm "$app/Contents/Resources/node-path"
cp "$work/node/node-v$node-darwin-arm64/bin/node" "$app/Contents/MacOS/node"
mkdir -p "$app/Contents/Frameworks" "$app/Contents/Resources/licenses"
ditto "$work/sparkle/Sparkle.framework" "$app/Contents/Frameworks/Sparkle.framework"
# Only sandboxed apps use Sparkle's XPC services.
rm -r "$app/Contents/Frameworks/Sparkle.framework/XPCServices" "$app/Contents/Frameworks/Sparkle.framework/Versions/B/XPCServices"
cp "$work/node/node-v$node-darwin-arm64/LICENSE" "$app/Contents/Resources/licenses/Node.txt"
cp "$work/sparkle/LICENSE" "$app/Contents/Resources/licenses/Sparkle.txt"
./scripts/macos/sign.sh "$app"
mkdir "$work/extensions" "$work/storage"
echo '{"op":"list"}' | "$app/Contents/MacOS/node" "$app/Contents/Resources/bridge/host.cjs" "$work/extensions" "$work/storage" > "$work/reply"
grep -q '"items"' "$work/reply" || { echo "The signed extension host didn't answer." >&2; exit 1; }

rm -rf "$out"
mkdir -p "$out" "$work/dmg"
ditto "$app" "$work/dmg/Bloodcast.app"
ln -s /Applications "$work/dmg/Applications"
hdiutil create -volname Bloodcast -srcfolder "$work/dmg" -format UDZO "$out/$name.dmg"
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
