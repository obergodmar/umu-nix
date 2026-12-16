case "${1:-}" in
--help)
  echo "Usage: $app_name [--install | --winecfg | --print-prefix | --help]"
  exit 0
  ;;
--print-prefix)
  printf '%s\n' "$WINEPREFIX"
  exit 0
  ;;
--install | --winecfg | '') ;;
*)
  echo "Unknown option: $1" >&2
  exit 2
  ;;
esac
umask 077
mkdir -p "$WINEPREFIX"
exec 9<"$WINEPREFIX"
flock -n 9 || {
  echo "Prefix is busy: $WINEPREFIX" >&2
  exit 1
}
export STEAM_COMPAT_LIBRARY_PATHS="$WINEPREFIX${STEAM_COMPAT_LIBRARY_PATHS:+:$STEAM_COMPAT_LIBRARY_PATHS}"
run() { umu-run "$@" 9>&-; }
drive="$WINEPREFIX/drive_c"
if [[ $dpi == auto ]]; then
  dpi=$(timeout 5 kscreen-doctor -j 2>/dev/null | jq -er '
    [.outputs[] | select(.enabled and (.scale | type == "number"))]
    | sort_by(if (.priority // 0) > 0 then .priority else 999999 end)
    | first.scale * 96 | round | select(. >= 96 and . <= 480)
  ') || dpi=""
fi
if [[ -n $dpi ]]; then
  run 'C:\windows\system32\reg.exe' add 'HKCU\Control Panel\Desktop' /v LogPixels /t REG_DWORD /d "$dpi" /f
fi
if [[ ${1:-} == --winecfg ]]; then
  run 'C:\windows\system32\winecfg.exe'
  exit
fi

target="$drive/$executable"
marker="$WINEPREFIX/.umu-launchers/$app_name.installer"
previous=""
if [[ -f $marker ]]; then previous=$(<"$marker"); fi
if [[ ${1:-} == --install || ! -f $target || ($reinstall_on_change == true && $installer != "$previous") ]]; then
  [[ -n $installer ]] || {
    echo "No installer configured for $target" >&2
    exit 1
  }
  run "$installer" "${installer_arguments[@]}"
  [[ -f $target ]] || {
    echo "Setup did not create $target" >&2
    exit 1
  }
  mkdir -p "$(dirname "$marker")"
  printf '%s\n' "$installer" >"$marker.tmp"
  mv -f "$marker.tmp" "$marker"
  if [[ ${1:-} == --install || $launch_after_install == false ]]; then exit 0; fi
fi
"${outer[@]}" umu-run "$target" "${arguments[@]}" 9>&-
