#!/bin/sh
# Download the Node and esbuild that extensions run on into $1. Both are
# checked against the hashes below before anything is kept.
set -eu
dest=${1:?Usage: runtime.sh /path/to/runtime}
node=26.15.1
node_sha=6c0bb15defe2f5ce840456c1fbb47a9e53a5783ae6a6da0014b73bb81f0d2d20
esbuild=0.28.2
esbuild_sha=1980cde09749094452b20d36ff267585ccb3f72749c7bc97291cd9996ccf5a2a
[ "$(uname -sm)" = "Darwin arm64" ] || { echo "This only supports Apple silicon Macs." >&2; exit 1; }
[ ! -f "$dest/$node-$esbuild/ready" ] || exit 0

mkdir -p "$dest"
rm -rf "$dest"/.new-*
work=$(mktemp -d "$dest/.new-XXXXXX")
trap 'rm -rf "$work"' EXIT
fetch() {
    /usr/bin/curl -fsSL --proto '=https' --proto-redir '=https' --retry 2 --connect-timeout 15 -o "$work/$1" "$2"
    echo "$3  $work/$1" | /usr/bin/shasum -a 256 -c -s -
}
fetch node.tar.xz "https://nodejs.org/dist/v$node/node-v$node-darwin-arm64.tar.xz" "$node_sha"
fetch esbuild.tgz "https://registry.npmjs.org/@esbuild/darwin-arm64/-/darwin-arm64-$esbuild.tgz" "$esbuild_sha"
/usr/bin/tar -xf "$work/node.tar.xz" -C "$work" --strip-components 1 "node-v$node-darwin-arm64/bin/node" "node-v$node-darwin-arm64/LICENSE"
/usr/bin/tar -xf "$work/esbuild.tgz" -C "$work" --strip-components 1 package/bin/esbuild
rm "$work/node.tar.xz" "$work/esbuild.tgz"
touch "$work/ready"
for old in "$dest"/*; do [ ! -e "$old" ] || rm -rf "$old"; done
mv "$work" "$dest/$node-$esbuild"
