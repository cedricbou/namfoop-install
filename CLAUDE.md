# CLAUDE.md — namfoop-install

Guides et scripts pour installer, régler et lancer namfoop sur chaque système. **La fiabilité en
live et la latence priment sur tout**, comme dans namfoop. Doc utilisateur : `README.md`.

## Ce dépôt et namfoop

- namfoop est un programme **qu'on installe**, pas une dépendance qu'on modifie : ce dépôt ne change
  rien au code de namfoop et n'y ouvre pas de PR. Un défaut de namfoop trouvé ici devient une
  **issue du dépôt namfoop**, à son style (`docs/style-issues.md`) ; ici, on le contourne au besoin,
  en disant qu'il est provisoire.
- On compile toujours **un tag** de namfoop, jamais `main` ; la version suivie est dans
  `VERSIONS.md`.
- Ce que namfoop sait faire ou vérifier lui-même (priorité temps réel, memlock, gouverneur, chemin
  de la bibliothèque), on le lit dans son guide (`docs/guide.md` du tag suivi) au lieu de le
  redécrire.

## Carte

```
guides/commun/        ce qui vaut pour tout Linux : compiler, bibliothèque, temps réel, console
guides/pi5-dietpi/    la machine de scène : image, noyau RT, réglages, écriture, démarrage, HAT
guides/endeavouros/   le poste de création : mode scène, PREEMPT_RT en option
scripts/              un script par geste ; scripts/lib/commun.sh pour ce qu'ils partagent
config/pedale/        la pédale : session et menu, écran, units systemd, foot.ini
tests/                essais sans matériel, rejoués par la CI
```

## Règles des scripts (non négociables)

- Bash, `set -euo pipefail`, `scripts/lib/commun.sh` pour le journal, la détection du système,
  `--dry-run` et les confirmations ; `shellcheck` sans avertissement (la CI le vérifie).
- **Idempotents** : relancer ne change rien. Chaque script a `status` ; tout ce qui modifie le
  système a son retour arrière (`off` / `revert`) et garde une copie de ce qu'il remplace.
- Jamais de redémarrage sans le demander. Jamais de son joué : on vérifie avec
  `namfoop run --master-db -120` ou la carte simulée (`--backend sim`).
- Ne lisent pas, ne copient pas, ne versionnent jamais une bibliothèque de sons (`library/`, `nam/`,
  `.nam`, `.wav`) : les droits appartiennent à leurs auteurs.
- Un agent n'a ni Pi ni carte son : il teste en `--dry-run`, dans un conteneur ou sur la carte
  simulée, et demande l'essai matériel à l'utilisateur.

## Cycle

issue → branche (`feat|fix|docs/<n°>-…`) → PR « Closes #n » → CI verte → squash merge. Jamais de
commit direct sur `main`. Une issue dont il ne reste que l'essai sur le matériel reste ouverte avec
l'étiquette `essai-materiel`.

**Les issues s'écrivent pour le bassiste** : un titre qui dit ce qu'il veut pouvoir faire, un corps
« En tant que… je veux… afin de… », une rubrique « Terminé quand » qui s'observe sur la machine. Le
détail technique (paquets, fichiers, pistes, mesures) va dans un commentaire `## Cadrage technique`.
Étiquettes de type : `epic`, `story`, `etude` (à trancher avant de coder), `chore`, `bug` ; de cible :
`pi5`, `endeavouros`, `commun`.

## Licence (GPL-3.0-or-later) : s'y conformer

- Tout fichier écrit ici est sous GPL-3.0-or-later. Chaque script commence par
  `# SPDX-License-Identifier: GPL-3.0-or-later` et `# Copyright (C) <année> les contributeurs de
  namfoop-install` ; `shellcheck` ne le vérifie pas, la CI si (`check.yml`).
- **Reprendre un fichier d'un autre projet** (unit systemd, script d'overlay, modèle de
  `dietpi.txt`…) : seulement si sa licence est compatible avec la GPL-3.0 (MIT, BSD, Apache-2.0,
  GPL-2.0-or-later, GPL-3.0). Garder son en-tête et sa licence, l'ajouter au tableau « Licence » du
  README. **GPL-2.0-only est incompatible** (DietPi, le noyau) : on ne copie pas leurs fichiers ; on
  écrit nos propres réglages et un script les applique au fichier en place.
- **Distribuer un binaire** (namfoop précompilé, noyau temps réel empaqueté) engage plus qu'un
  script : joindre la licence et un lien vers la **source exacte** (tag de namfoop ; pour un noyau,
  la source, la `.config` et les correctifs, publiés au même endroit et aussi longtemps que le
  binaire), avec les textes de licence de ce qui y est embarqué (voir la table « Licences » du
  README de namfoop pour le binaire namfoop).
- Rien de ce dépôt ne versionne un son, un modèle, une IR, ni une police.

## Conventions

- Tout en **français** : guides, messages des scripts, commentaires ; identifiants en anglais.
- Un guide dit **le pourquoi** de chaque réglage et **comment revenir en arrière**.
- Un fait mesuré (latence, `cyclictest`, chauffe) donne la machine, le noyau et la date, et
  **remplace** le précédent au lieu de s'empiler.
