#!/usr/bin/env bash
set -euo pipefail

if ! command -v ibus >/dev/null 2>&1; then
  exit 0
fi

if ! pgrep -x ibus-daemon >/dev/null 2>&1; then
  ibus-daemon -drx >/dev/null 2>&1 || true
  sleep 0.4
fi

CUR="$(ibus engine 2>/dev/null || true)"
if [[ "${CUR}" == "OpenBangla" ]]; then
  ibus engine "xkb:us::eng"
  if command -v notify-send >/dev/null 2>&1; then
    notify-send -t 1200 -u low -h string:x-canonical-private-synchronous:kb-layout "Keyboard: English (US)" "Press Super+Space for বাংলা" || true
  fi
else
  ibus engine "OpenBangla"
  if command -v notify-send >/dev/null 2>&1; then
    notify-send -t 1200 -u low -h string:x-canonical-private-synchronous:kb-layout "Keyboard: বাংলা (OpenBangla)" "Press Super+Space for English" || true
  fi
fi
