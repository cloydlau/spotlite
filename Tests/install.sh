#!/bin/bash
# Run from a built checkout. Isolate login and process checks from the real desktop.
set -euo pipefail
sandbox=$(mktemp -d)
trap 'rm -rf "$sandbox"' EXIT
export HOME="$sandbox/测试 User"
mkdir -p "$HOME" "$sandbox/bin"
export PATH="$sandbox/bin:$PATH"
cat > "$sandbox/bin/launchctl" <<'SH'
#!/bin/bash
case "$1" in
    print-disabled) exit 0 ;;
    print) [[ "$2" == "gui/$UID" || -f "$HOME/loaded" ]] ;;
    bootout) rm -f "$HOME/loaded" ;;
    bootstrap)
        if [[ -f "$HOME/fail-once" ]]; then rm "$HOME/fail-once"; exit 1; fi
        [[ $(plutil -extract ProgramArguments.2 raw "$3") == "$HOME/Applications/Spotlite.app" ]] || exit 1
        touch "$HOME/loaded" ;;
    *) exit 1 ;;
esac
SH
cat > "$sandbox/bin/ps" <<'SH'
#!/bin/bash
if [[ -f "$HOME/loaded" ]]; then echo "123 $HOME/Applications/Spotlite.app/Contents/MacOS/Spotlite"; fi
SH
chmod +x "$sandbox/bin/"*
app="$HOME/Applications/Spotlite.app"
agent="$HOME/Library/LaunchAgents/local.spotlite.plist"
bash Scripts/install.sh
codesign --verify --strict "$app"
for key in CFBundleName CFBundleDisplayName CFBundleExecutable; do
    test "$(plutil -extract "$key" raw "$app/Contents/Info.plist")" = Spotlite
done
test -x "$app/Contents/MacOS/Spotlite"
icon=$(plutil -extract CFBundleIconFile raw "$app/Contents/Info.plist")
cmp "assets/brand/app-icon-macos.icns" "$app/Contents/Resources/$icon"
iconutil -c iconset "$app/Contents/Resources/$icon" -o "$sandbox/installed.iconset"
test -s "$sandbox/installed.iconset/icon_16x16.png"
test -s "$sandbox/installed.iconset/icon_512x512@2x.png"
test -f "$HOME/loaded"
test "$(plutil -extract ProgramArguments raw "$agent")" = 3
test "$(plutil -extract ProgramArguments.2 raw "$agent")" = "$app"
# Simulate an upgrade from the previous case-preserving bundle name.
mv "$app" "$HOME/Applications/SpotLite.app"
touch "$HOME/Applications/SpotLite.app/old-version"
bash Scripts/install.sh
test ! -e "$app/old-version"
test "$(find "$HOME/Applications" -maxdepth 1 -iname 'spotlite.app' -print)" = "$app"
touch "$app/keep-on-failure"
touch "$HOME/fail-once"
if bash Scripts/install.sh; then exit 1; fi
test -f "$app/keep-on-failure"
test -f "$HOME/loaded"
plutil -lint "$agent"
echo "Installation, update and rollback checks passed."
