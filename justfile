set shell := ["bash", "-euo", "pipefail", "-c"]

# linux needs the gtk-aware clang wrapper
blood := if os() == "linux" { "BLOOD_CC=" + quote(justfile_directory() / "linux-cc") + " blood" } else { "blood" }

# list recipes
default:
    @just --list --unsorted

# typecheck and ownership
check:
    {{ blood }} check

# run blood tests, extra args go to blood test (e.g. just test -k emoji)
test *args:
    {{ blood }} test {{ args }}

# lint like CI does
lint:
    {{ blood }} lint bloodcast

# apply lint fixes
fix:
    {{ blood }} lint --fix bloodcast

# run benchmarks, extra args go to blood bench
bench *args:
    {{ blood }} bench {{ args }}

# install bridge dependencies from the lockfile
bridge-install:
    bun install --cwd bridge --frozen-lockfile --ignore-scripts

# run the bridge tests
bridge-test: bridge-install
    cd bridge && bun test

# everything the release workflow checks
ci: check test lint bridge-test

# dev build of the binary
build *args:
    {{ blood }} build {{ args }}

# optimized build, same flags as the mac app
build-release:
    {{ blood }} build --opt=z --lto=full

# build dist/Bloodcast.app
[macos]
app:
    ./mac-app

# build and open the app
[macos]
run: app
    open dist/Bloodcast.app

# build and run the binary
[linux]
run: build bridge-install
    ./bloodcast

# force kill the app and its helpers, wherever it runs from
[macos]
stop:
    pkill -9 -f "Bloodcast[.]app/Contents/MacOS/|/runtime/[0-9a-f]{64}/Bridge " || [[ $? -eq 1 ]]

# force kill the app and its bridge
[linux]
stop:
    pkill -9 -x bloodcast || [[ $? -eq 1 ]]
    pkill -9 -f "bridge/bridge[.]cjs" || [[ $? -eq 1 ]]

# build the app and copy it to /Applications
[macos]
install: app
    -osascript -e 'quit app "Bloodcast"'
    ditto dist/Bloodcast.app /Applications/Bloodcast.app

# signed and notarized downloads plus the update feed, needs the signing env (see docs/development.md)
[macos]
release version:
    BLOODCAST_VERSION={{ quote(version) }} ./scripts/macos/release.sh

# regenerate data/emoji.txt from unicode and CLDR
emoji:
    python3 scripts/emoji.py > data/emoji.txt.tmp
    mv data/emoji.txt.tmp data/emoji.txt

# regenerate data/places.txt from geonames and ourairports
places:
    python3 scripts/places.py > data/places.txt.tmp
    mv data/places.txt.tmp data/places.txt

# regenerate all generated data
data: emoji places

# check for a newer blood release
outdated:
    blood update --check

# move the project to a new blood version (e.g. just upgrade 0.0.25), needs a clean tree
upgrade version:
    #!/usr/bin/env bash
    set -euo pipefail
    version={{ quote(version) }}
    [[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "use a version like 0.0.25, not $version" >&2; exit 1; }
    blood toolchain install "$version"
    BLOOD_TOOLCHAIN=local blood rewrite --to "$version" --apply
    sha=$(git ls-remote https://github.com/anomalyco/blood.git "refs/tags/v$version" | cut -f 1)
    [[ -n "$sha" ]] || { echo "no v$version tag on anomalyco/blood" >&2; exit 1; }
    perl -pi -e "s{setup-blood\@[0-9a-f]{40} # v[0-9.]+}{setup-blood\@$sha # v$version}" .github/workflows/release.yml
    perl -pi -e "s{Blood [0-9]+\.[0-9]+\.[0-9]+\]\(https://github.com/anomalyco/blood/releases/tag/v[0-9.]+\)}{Blood $version](https://github.com/anomalyco/blood/releases/tag/v$version)}" docs/development.md
    just ci build-release
    git status --short

# remove build output and the old in-repo blood store
clean:
    rm -rf dist bloodcast bloodcast.exe .blood
