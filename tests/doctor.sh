#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 les contributeurs de namfoop-install
#
# namfoop-doctor juge les droits de la pédale quand elle tourne, pas ceux de la session SSH.
set -euo pipefail
HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
export LANG=C.UTF-8

# fake_proc PID SERVICE RTPRIO MEMLOCK
fake_proc() {
  mkdir -p "$T/$1"
  echo namfoop >"$T/$1/comm"
  echo "0::/system.slice/$2" >"$T/$1/cgroup"
  printf '%-25s %-20s %-20s %s\n' "Max locked memory" "$4" "$4" bytes "Max realtime priority" "$3" "$3" "" >"$T/$1/limits"
}
# expect MOTIF DESCRIPTION
expect() {
  local out
  out=$( (ulimit -r 0 2>/dev/null; NAMFOOP_PROC="$T" "$HERE/../scripts/namfoop-doctor" 2>&1) || true)
  if grep -- "$1" <<<"$out" >/dev/null; then echo "✓ $2"; else echo "✗ $2" >&2; echo "$out" >&2; exit 1; fi
}

fake_proc 41 ssh.service 95 unlimited
expect "pour l'utilisateur" "pédale arrêtée : droits de la session"
fake_proc 42 namfoop-scene.service 95 unlimited
expect "autorisée jusqu'à 95" "pédale en marche : ses droits, même par SSH"
fake_proc 42 namfoop-scene.service 0 8388608
expect "plafonnée à 0" "pédale sans priorité temps réel : signalé"
expect "limitée à 8192 Ko" "pédale sans mémoire verrouillable : signalé"
