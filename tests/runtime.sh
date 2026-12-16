#!/usr/bin/env bash
set -euo pipefail
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export WINEPREFIX="$tmp/test prefix" TRACE="$tmp/trace"
export PATH="$tmp:$PATH"
cat >"$tmp/umu-run" <<'MOCK'
#!/usr/bin/env bash
printf '%s\n' "$@" >> "$TRACE"
mkdir -p "$WINEPREFIX/drive_c"
case "$1" in
setup) [[ ! -e $WINEPREFIX/fail ]] && touch "$WINEPREFIX/drive_c/test app.exe" ;;
esac
MOCK
chmod +x "$tmp/umu-run"
invoke() (
  app_name=test
  executable='test app.exe'
  installer=setup
  installer_arguments=("--flag with space")
  arguments=("literal argument")
  launch_after_install=true
  reinstall_on_change=true
  outer=()
  dpi=""
  source module/launch.sh
)
[[ $(invoke --print-prefix) == "$WINEPREFIX" && ! -d $WINEPREFIX ]]
invoke
grep -Fxq -- '--flag with space' "$TRACE"
grep -Fxq 'literal argument' "$TRACE"
invoke
[[ $(grep -c '^setup$' "$TRACE") == 1 ]]
invoke --install
[[ $(grep -c '^setup$' "$TRACE") == 2 ]]
(
  exec 8<"$WINEPREFIX"
  flock 8
  if invoke; then exit 1; fi
)
rm "$WINEPREFIX/drive_c/test app.exe"
touch "$WINEPREFIX/fail"
if invoke; then exit 1; fi
rm "$WINEPREFIX/fail"
invoke
