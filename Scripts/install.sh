#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

fail() { echo "Spotlite: $*" >&2; exit 1; }
[[ $(uname -s) == Darwin && $UID != 0 ]] || fail "请在 Mac 上以当前登录用户运行，勿使用 sudo。"
domain="gui/$UID"
label=local.spotlite
app="$HOME/Applications/Spotlite.app"
agent="$HOME/Library/LaunchAgents/$label.plist"
launchctl print "$domain" >/dev/null || fail "请登录 Mac 桌面后再安装。"
if launchctl print-disabled "$domain" | grep -Eq '"local\.spotlite"[[:space:]]*=>[[:space:]]*(disabled|true)'; then
    fail "请在系统设置的登录项中允许 Spotlite 后再试。"
fi
[[ ! -L "$agent" ]] || fail "安装路径存在符号链接，请检查。"
# Preserve the actual spelling for rollback, including on case-insensitive volumes.
previous=""
for candidate in "$HOME/Applications"/Spot[Ll]ite.app; do
    [[ ! -L "$candidate" ]] || fail "安装路径存在符号链接，请检查。"
    [[ -e "$candidate" ]] || continue
    [[ -z "$previous" ]] || fail "检测到两个不同的 Spotlite 安装目录，请仅保留一个。"
    [[ $(plutil -extract CFBundleIdentifier raw "$candidate/Contents/Info.plist") == "$label" ]] || fail "应用路径已被占用。"
    previous="$candidate"
done
if [[ -e "$agent" ]]; then
    [[ $(plutil -extract Label raw "$agent") == "$label" ]] || fail "登录启动项路径已被占用。"
fi

running() {
    ps -U "$(id -un)" -o pid=,comm= | awk -v path="$app/Contents/MacOS/Spotlite" \
        -v legacy="$HOME/Applications/SpotLite.app/Contents/MacOS/SpotLite" \
        '{ pid=$1; sub(/^ *[0-9]+ +/,""); if ($0 == path || $0 == legacy) print pid }'
}
stop_app() {
    local pid
    for pid in $(running); do kill -TERM "$pid"; done
    for ((i=0; i<40; i++)); do
        [[ -z $(running) ]] && return 0
        sleep 0.1
    done
    echo "请退出 Spotlite 后重试。" >&2
    return 1
}

mkdir -p "$HOME/Applications" "$HOME/Library/LaunchAgents"
stage=$(mktemp -d "$HOME/Applications/.spotlite.XXXXXXXX")
trap 'rm -rf "$stage"' EXIT
ditto .build/Spotlite.app "$stage/Spotlite.app"
codesign --verify --strict "$stage/Spotlite.app"
plutil -insert ProgramArguments.2 -string "$app" -o "$stage/agent.plist" local.spotlite.plist.in
plutil -lint "$stage/agent.plist"
loaded=0
if launchctl print "$domain/$label" >/dev/null 2>&1; then
    [[ -f "$agent" ]] || fail "同名登录任务已注册，请检查其来源。"
    launchctl bootout "$domain/$label"
    loaded=1
fi
rollback() {
    trap - ERR
    set +e
    launchctl bootout "$domain/$label" 2>/dev/null
    if [[ ! -e "$stage/Spotlite.app" ]]; then mv "$app" "$stage/Spotlite.app"; fi
    if [[ ! -e "$stage/agent.plist" ]]; then mv "$agent" "$stage/agent.plist"; fi
    if [[ -e "$stage/previous.app" ]]; then mv "$stage/previous.app" "$previous" || trap - EXIT; fi
    if [[ -e "$stage/previous.plist" ]]; then mv "$stage/previous.plist" "$agent" || trap - EXIT; fi
    if [[ $loaded == 1 ]]; then launchctl bootstrap "$domain" "$agent"; fi
    fail "安装失败，已尝试还原原有应用和启动项。"
}
trap rollback ERR
stop_app
if [[ -n "$previous" ]]; then mv "$previous" "$stage/previous.app"; fi
if [[ -e "$agent" ]]; then mv "$agent" "$stage/previous.plist"; fi
mv "$stage/Spotlite.app" "$app"
mv "$stage/agent.plist" "$agent"
launchctl bootstrap "$domain" "$agent"
launchctl print "$domain/$label" >/dev/null
for ((i=0; i<50; i++)); do
    if [[ -n $(running) ]]; then
        trap - ERR
        echo "Spotlite 已启动，登录启动项已加载。请在访达中按 ⌘F 验证搜索。"
        exit 0
    fi
    sleep 0.2
done
echo "启动超时，请检查是否已有其他位置的 Spotlite 正在运行。" >&2
rollback
