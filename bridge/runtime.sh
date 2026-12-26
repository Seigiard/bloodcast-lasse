#!/bin/sh
# Download the compiled bridge that runs Raycast extensions into $1. The address
# and SHA-256 come from download.txt, which the release build writes beside this.
set -eu
dest=${1:?Usage: runtime.sh /path/to/runtime}
{ read -r url; read -r sum; } < "$(dirname "$0")/download.txt"
[ ! -x "$dest/$sum/Bridge" ] || exit 0
[ "$(uname -sm)" = "Darwin arm64" ] || { echo "This only supports Apple silicon Macs." >&2; exit 1; }

mkdir -p "$dest"
rm -rf "$dest"/.new-*
work=$(mktemp -d "$dest/.new-XXXXXX")
trap 'rm -rf "$work"' EXIT
/usr/bin/curl -fsSL --proto '=https' --proto-redir '=https' --retry 2 --connect-timeout 15 -o "$work/bridge.tar.xz" "$url"
echo "$sum  $work/bridge.tar.xz" | /usr/bin/shasum -a 256 -c -s -
/usr/bin/tar -xf "$work/bridge.tar.xz" -C "$work"
rm "$work/bridge.tar.xz"
for old in "$dest"/*; do [ ! -e "$old" ] || rm -rf "$old"; done
mv "$work" "$dest/$sum"
