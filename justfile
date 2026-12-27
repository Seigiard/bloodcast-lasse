set shell := ["bash", "-euo", "pipefail", "-c"]

# windows powershell 5.1 ships everywhere, so recipes avoid pwsh-only syntax
set windows-shell := ["powershell.exe", "-NoLogo", "-NoProfile", "-Command"]

# linux needs the gtk-aware clang wrapper
blood := if os() == "linux" { "BLOOD_CC=" + quote(justfile_directory() / "linux-cc") + " blood" } else { "blood" }
python := if os() == "windows" { "python" } else { "python3" }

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
[working-directory("bridge")]
bridge-test: bridge-install
    bun test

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

# build and run the binary
[windows]
run: build bridge-install
    ./bloodcast.exe

# force kill the app and its helpers, wherever it runs from
[macos]
stop:
    pkill -9 -f "Bloodcast[.]app/Contents/MacOS/|/runtime/[0-9a-f]{64}/Bridge " || [[ $? -eq 1 ]]

# force kill the app and its bridge
[linux]
stop:
    pkill -9 -x bloodcast || [[ $? -eq 1 ]]
    pkill -9 -f "bridge/bridge[.]cjs" || [[ $? -eq 1 ]]

# force kill the app and its bridge
[windows]
stop:
    Get-Process | Where-Object { $_.ProcessName -eq 'bloodcast' } | Stop-Process -Force
    Get-CimInstance Win32_Process | Where-Object { $_.Name -eq 'bun.exe' -and $_.CommandLine -match 'bridge[\\/]bridge\.cjs' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force }

# build the app and copy it to /Applications
[macos]
install: app
    -osascript -e 'quit app "Bloodcast"'
    ditto dist/Bloodcast.app /Applications/Bloodcast.app

# release origin/main from ci, nextver picks the version and the workflow signs and publishes it
[unix]
release:
    #!/usr/bin/env bash
    set -euo pipefail
    git fetch --quiet origin main
    [[ "$(git rev-parse HEAD)" == "$(git rev-parse origin/main)" ]] || { echo "the release builds origin/main, so push or pull main first" >&2; exit 1; }
    gh workflow run release.yml --ref main -f publish=true
    echo "started, follow it with: gh run watch \$(gh run list --workflow release.yml --limit 1 --json databaseId --jq '.[0].databaseId')"

# the same release built on this mac, needs the signing env (see docs/development.md)
[macos]
release-local:
    ./scripts/macos/release.sh

# python writes the file itself (utf-8, lf) since shell redirects differ per platform
[private]
generate name:
    {{ python }} -c "import os, runpy, sys; sys.stdout = open('data/{{ name }}.txt.tmp', 'w', encoding='utf-8', newline='\n'); runpy.run_path('scripts/{{ name }}.py', run_name='__main__'); sys.stdout.close(); os.replace('data/{{ name }}.txt.tmp', 'data/{{ name }}.txt')"

# regenerate data/emoji.txt from unicode and CLDR
emoji: (generate "emoji")

# regenerate data/places.txt from geonames and ourairports
places: (generate "places")

# regenerate all generated data
data: emoji places

# check for a newer blood release
outdated:
    blood update --check

# move the project to a new blood version (e.g. just upgrade 0.0.25), needs a clean tree
[unix]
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

# blood has no rewrite or toolchain install on windows yet
[windows]
upgrade version:
    throw "blood rewrite and blood toolchain install don't exist on windows yet, run just upgrade {{ version }} on macOS, linux or WSL"

# remove build output and the old in-repo blood store
[unix]
clean:
    rm -rf dist bloodcast .blood

# remove build output and the old in-repo blood store
[windows]
clean:
    foreach ($path in 'dist', 'bloodcast.exe', 'bloodcast.pdb', 'bloodcast.lib', 'bloodcast.exp', '.blood') { if (Test-Path $path) { Remove-Item -Recurse -Force $path } }
