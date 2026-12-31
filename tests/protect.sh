#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 les contributeurs de namfoop-install
#
# La protection en écriture, sans rien toucher : la table des montages que namfoop-init prépare, et le
# refus des autres scripts sur un système protégé. Le reste s'essaie dans une machine virtuelle.
set -euo pipefail
HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
export LANG=C.UTF-8
fail() { echo "✗ $1" >&2; exit 1; }

cat >"$T/fstab" <<'F'
# commentaire
tmpfs /tmp tmpfs noatime 0 0
UUID=1 / ext4 noatime,lazytime,rw 0 1
UUID=2 /boot/firmware vfat noatime,lazytime,rw 0 2
/var/swap none swap sw 0 0
UUID=3 /mnt/namfoop-data ext4 noatime,nofail 0 2
F
# Le programme awk de namfoop-init, tel quel.
prog=$(sed -n "/^awk '\/^/,/^  {print}'/p" "$HERE/../config/pedale/namfoop-init" | sed "1s/^awk '//; \$s/'.*//")
[[ -n $prog ]] || fail "programme awk introuvable dans namfoop-init"
awk "$prog" "$T/fstab" >"$T/out"
diff - "$T/out" <<'F' || fail "table des montages protégée"
# commentaire
tmpfs /tmp tmpfs noatime 0 0
UUID=2 /boot/firmware vfat ro,noatime,lazytime 0 0
UUID=3 /mnt/namfoop-data ext4 noatime,nofail 0 2
F
echo "✓ système protégé : racine et échange retirés, démarrage en lecture seule, données gardées"

mkdir -p "$T/etc"
: >"$T/etc/namfoop-protected"
for s in "namfoop-boot off" "namfoop-pi off" "namfoop-rights on" "namfoop-build deps"; do
  # shellcheck disable=SC2086  # commande et argument
  if out=$(NAMFOOP_PI_ROOT="$T" NAMFOOP_TARGET=pi5-dietpi "$HERE/../scripts/"$s --yes --dry-run 2>&1); then
    fail "$s aurait dû refuser"
  fi
  grep 'protégé en écriture' <<<"$out" >/dev/null || fail "$s : $out"
  echo "✓ système protégé : $s refuse"
done
