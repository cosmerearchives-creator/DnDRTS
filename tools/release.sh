#!/bin/bash
# Builds everything for a release: tools/release.sh 0.18
# Makes build/DnDRTS.apk, build/DnDRTS.exe, the game data both of them update from, and update.json.
# Then publish with: tools/release.sh 0.18 publish "Title"   (reads build/notes.md)
# Installed games look at the newest full release, so never mark one as a pre-release.
set -e
cd "$(dirname "$0")/.."
V=$1
SHELL_NO=$(sed -n 's/^const SHELL := //p' scripts/boot.gd)
REPO=cosmerearchives-creator/DnDRTS
FILES="build/DnDRTS.apk build/DnDRTS.exe build/data.pck build/update.json"
[[ $V =~ ^[0-9]+\.[0-9]+$ ]] || { echo "Give a version like 0.18"; exit 1; }
if [ "$2" = publish ]; then
	grep -q "\"version\": \"$V\"" build/update.json || { echo "Build $V first"; exit 1; }
	gh release create "v$V" $FILES -R $REPO --target main --latest --title "$3" --notes-file build/notes.md
	exit
fi
G=${GODOT:-$(ls "$LOCALAPPDATA"/Microsoft/WinGet/Packages/GodotEngine*/Godot_v4.8-stable_win64_console.exe)}
sed -i "s/^config\/version=.*/config\/version=\"$V\"/" project.godot
sed -i "s/^const NAME := .*/const NAME := \"$V\"/" scripts/version.gd
sed -i "s/^version\/name=.*/version\/name=\"$V\"/; s/^version\/code=.*/version\/code=${V#*.}/; s/_version=\"[0-9.]*\"/_version=\"$V.0.0\"/" export_presets.cfg
"$G" --headless --path . --import > build/export.log 2>&1
# The two ways to export share the import folder, so one after the other.
"$G" --headless --path . --export-debug Android build/DnDRTS.apk >> build/export.log 2>&1
"$G" --headless --path . --export-release Windows build/DnDRTS.exe >> build/export.log 2>&1
# Nothing in the data depends on the system (no VRAM textures), so one file serves both.
"$G" --headless --path . --export-pack Windows build/data.pck >> build/export.log 2>&1
if grep -E "SCRIPT ERROR|Parse Error" build/export.log; then exit 1; fi
DATA="{\"url\": \"https://github.com/$REPO/releases/download/v$V/data.pck\", \"size\": $(stat -c %s build/data.pck), \"sha256\": \"$(sha256sum build/data.pck | cut -c1-64)\"}"
echo "{\"version\": \"$V\", \"shell\": $SHELL_NO, \"data\": $DATA}" > build/update.json
cat build/update.json
ls -la $FILES
