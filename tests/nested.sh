#!/usr/bin/env bash
# Smoke test: starts a shell from THIS tree in a nested niri (own D-Bus session, scratch state, MODEX_TEST=1),
# started the way the live desktop starts it (islands: `qs -c modex` through a linked config dir in a scratch HOME),
# checks that it answers on IPC, takes a screenshot and prints QML warnings. The live shell is not touched.
# usage: tests/nested.sh islands|current OUTDIR [script-run-inside]
set -euo pipefail
root="$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)"
which="${1:?islands|current}"; out="$(mkdir -p "${2:?outdir}" && cd "$2" && pwd)"; extra="${3:-}"
mkdir -p "$out/cfg" "$out/state" "$out/home/.config/quickshell"
if [ "$which" = current ]; then target=(-p "$root/quickshell-current")
else ln -sfn "$root/quickshell" "$out/home/.config/quickshell/modex"; target=(-c modex); fi
[ -e "$out/cfg/shell.json" ] || echo '{"theme":"glass"}' > "$out/cfg/shell.json"
MODEX_STATE_DIR="$out/state" MODEX_CONFIG_DIR="$out/cfg" MODEX_NO_GSETTINGS=1 "$root/scripts/modex-theme" apply "${MODEX_NESTED_THEME:-glass}" --out "$out/state" >/dev/null 2>&1 || true
cat > "$out/inside.sh" <<INNER
#!/usr/bin/env bash
exec >"$out/inside.log" 2>&1
export MODEX_CONFIG_DIR="$out/cfg" MODEX_STATE_DIR="$out/state" MODEX_ROOT="$root" MODEX_TEST=1 MODEX_NO_GSETTINGS=1
export HOME="$out/home" XDG_CONFIG_HOME="$out/home/.config" OUT="$out"
unset XDG_CACHE_HOME XDG_STATE_HOME XDG_DATA_HOME
qs ${target[*]@Q} >"$out/qs.log" 2>&1 &
c() { qs ${target[*]@Q} ipc call modex "\$@"; }
shot() { niri msg action screenshot-screen --path "\$OUT/\$1.png"; sleep 0.8; }
for i in \$(seq 50); do c islandState >/dev/null 2>&1 && break; sleep 0.2; done
sleep 1.5
echo "state: \$(c islandState)"; echo "layout: \$(c layoutCheck)"
shot rest
[ -n "$extra" ] && . "$extra"
qs ${target[*]@Q} kill || true
niri msg action quit --skip-confirmation
INNER
chmod +x "$out/inside.sh"
printf 'spawn-at-startup "%s"\nhotkey-overlay { skip-at-startup; }\nscreenshot-path null\n' "$out/inside.sh" > "$out/niri.kdl"
# the shell's blur layer rule, so the nested session shows blur like the live one
printf 'layer-rule {\n    match namespace="^modex-(bar|island|dock|panel)"\n    background-effect { xray false; }\n}\n' >> "$out/niri.kdl"
timeout "${MODEX_NESTED_TIMEOUT:-90}" dbus-run-session niri -c "$out/niri.kdl" > "$out/niri.log" 2>&1 || true
cat "$out/inside.log" 2>/dev/null || echo "the nested session produced no log (see $out/niri.log)"
echo "--- QML warnings and errors"
grep -E 'WARN|ERROR' "$out/qs.log" 2>/dev/null | grep -vE 'built against Qt|qt\.svg' | sort | uniq -c | head -30 || true
