#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 les contributeurs de namfoop-install
#
# Essaie la session de la pédale (config/pedale/namfoop-session) avec un faux namfoop et une fausse
# carte son, dans une vraie session dtach. Sans son, sans carte, sans root. Demande dtach.
set -euo pipefail
HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
command -v dtach >/dev/null || { echo "dtach manque : apt install dtach" >&2; exit 2; }

T=$(mktemp -d)
MASTER=""
cleanup() {
  [[ -z $MASTER ]] || kill "$MASTER" 2>/dev/null || true
  pkill -KILL -f "$T/namfoop" 2>/dev/null || true
  rm -rf "$T"
}
trap cleanup EXIT

export HOME="$T/home" LANG=C.UTF-8 TERM=xterm-256color
export NAMFOOP="$T/namfoop" NAMFOOP_SND="$T/snd" NAMFOOP_PROC_ASOUND="$T/asound"
export NAMFOOP_CPU=0 MENU_SECONDS=3 CARD_GRACE=2 T
unset XDG_CONFIG_HOME XDG_DATA_HOME NAMFOOP_LIBRARY NAMFOOP_ARGS
LIB="$HOME/.local/share/namfoop/library"
mkdir -p "$HOME/.config/namfoop" "$T/snd" "$T/asound"

# Faux namfoop : note son lancement, « setup » écrit un profil, « browse » tient la carte ouverte,
# sourd à SIGTERM comme le vrai quand sa carte a disparu, et s'arrête sur q (0) ou x (plantage).
cat >"$NAMFOOP" <<'F'
#!/usr/bin/env bash
echo "$*" >>"$T/log"
case "$*" in
  *setup) mkdir -p "$HOME/.config/namfoop/profiles"; echo >"$HOME/.config/namfoop/profiles/c.toml" ;;
  *browse)
    exec 9<>"$T/snd/pcmC1D0c"
    trap '' TERM
    while :; do
      read -rsn1 -t 0.2 k || continue
      [[ $k == q ]] && exit 0
      [[ $k == x ]] && exit 3
    done ;;
esac
F
chmod +x "$NAMFOOP"

plug() { : >"$T/snd/pcmC1D0c"; mkdir -p "$T/asound/card1/pcm0c"; }
unplug() { rm -rf "$T/snd/pcmC1D0c" "$T/asound/card1"; }
keys() { printf '%b' "$1" | dtach -p "$T/sock"; }
count() { grep -c -- "$1" "$T/log" 2>/dev/null || true; }
fail() { echo "✗ $1" >&2; echo "--- lancements :" >&2; cat "$T/log" >&2 || true; exit 1; }
# until_count MOTIF N SECONDES DESCRIPTION : attend N lancements exactement.
until_count() {
  local i
  for ((i = 0; i < $3 * 10; i++)); do
    [[ $(count "$1") == "$2" ]] && { echo "✓ $4"; return; }
    sleep 0.1
  done
  fail "$4"
}

dtach -N "$T/sock" -r winch "$HERE/../config/pedale/namfoop-session" >/dev/null 2>&1 &
MASTER=$!
sleep 1.5
[[ ! -e $T/log ]] || fail "sans carte, rien ne se lance"
echo "✓ sans carte, rien ne se lance"

plug
until_count setup 1 5 "carte branchée la première fois : l'assistant s'ouvre"
sleep 1; keys '\r'; until_count 'calibrate --instrument Ma basse' 1 5 "puis la calibration, sous un nom par défaut"
sleep 1; keys '\r'; until_count browse 1 5 "puis le jeu"
[[ -s $LIB/ir/namfoop-depart/Neutre.wav ]] || fail "bibliothèque vide : IR neutre posée"
[[ $(stat -c %s "$LIB/ir/namfoop-depart/Neutre.wav") == 556 ]] || fail "IR neutre de la bonne taille"
echo "✓ bibliothèque vide : IR neutre posée"

keys x; until_count browse 2 5 "namfoop plante : il repart"
sleep 0.5; keys q; sleep 1
[[ $(count browse) == 2 ]] || fail "quitter ouvre le menu"
echo "✓ quitter ouvre le menu"
until_count browse 3 6 "menu laissé seul : le jeu reprend"

sleep 1; unplug; sleep 0.2; plug
until_count browse 4 5 "carte débranchée et rebranchée aussitôt : le jeu reprend"
sleep 1; unplug; sleep 4
[[ $(count browse) == 4 ]] || fail "carte absente : on attend"
pgrep -f "$T/namfoop.*browse" >/dev/null && fail "carte absente : namfoop bloqué est arrêté"
plug; until_count browse 5 5 "carte revenue plus tard : le jeu reprend"

mkdir -p "$LIB/nam/pack"; : >"$LIB/nam/pack/a.nam"
sleep 1; keys q; until_count browse 6 8 "retour au jeu"
[[ ! -e $LIB/ir/namfoop-depart ]] || fail "de vrais sons sont là : IR neutre retirée"
echo "✓ de vrais sons sont là : IR neutre retirée"

# Une coupure pendant un enregistrement laisse un fichier vide ; un nouveau réglage, lui, est copié.
mkdir -p "$LIB/presets"; echo 'gain = 1' >"$LIB/presets/a.toml"; echo 'set = "x"' >"$HOME/.config/namfoop/config.toml"
sleep 1; keys x; until_count browse 7 8 "relance : les réglages sont copiés"
sleep 0.5; : >"$LIB/presets/a.toml"; head -c 9 /dev/zero >"$HOME/.config/namfoop/config.toml"
keys x; until_count browse 8 8 "relance avec deux fichiers abîmés"
[[ $(cat "$LIB/presets/a.toml") == 'gain = 1' && $(cat "$HOME/.config/namfoop/config.toml") == 'set = "x"' ]] ||
  fail "réglages abîmés : la copie est remise"
echo "✓ réglages abîmés : la copie est remise"
[[ -z $(find "$HOME/.local/share/namfoop/copies" -type f ! -name '*.toml') ]] || fail "aucun son copié"
echo "✓ aucun son copié"

sleep 1; keys q; sleep 0.7; keys '\e[B'; sleep 0.3; keys '\r'
until_count setup 2 5 "menu : la flèche et Entrée ouvrent la carte son"
sleep 1; keys 4; until_count midi 1 5 "menu : le chiffre 4 ouvre le MIDI"
echo "tout est bon"
