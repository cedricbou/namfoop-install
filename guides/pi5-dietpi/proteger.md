# Protéger le Pi des coupures de courant

Sur scène, on débranche. Une fois le Pi protégé, une coupure ne peut plus abîmer le système : il reste
en lecture seule, et tes sons et tes réglages vivent à part, sur leur propre partition.

**État** : essayé le 31 décembre 2026 dans une machine virtuelle (QEMU, Pi 3 simulé) avec la vraie image
DietPi et le noyau `6.18.65+rpt-rpi-v8-rt` : partage du disque, protection, coupures en pleine écriture,
déverrouillage, retour arrière. **L'essai sur un vrai Pi 5 reste à faire** (#10, #11).

## Avant

- **Garde une copie de ce qui compte** (sons, réglages). La première fois, le disque est partagé en
  deux. Rien n'est effacé, mais une coupure pendant cette minute peut abîmer le système.
- Fais les mises à jour d'abord : ensuite, il faudra déverrouiller.

## Protéger

```sh
scripts/namfoop-protect on
sudo reboot
```

1. Le Pi partage le disque et le dit à l'écran. **Ne coupe pas le courant.** Il redémarre seul.
2. namfoop s'ouvre comme d'habitude. Tes sons et tes réglages sont déjà sur leur partition.
3. Éteins par le menu. **À partir de l'allumage suivant, le Pi est protégé.**

`scripts/namfoop-protect status` dit où on en est.

## Ce qui est gardé, ce qui est oublié

| Gardé | Oublié à l'extinction |
| :--- | :--- |
| les sons, presets, sets, instruments et calibrations | tout le reste : paquets installés, réglages du système, journaux |
| les réglages de namfoop (carte son, MIDI) | les fichiers créés ailleurs dans le dossier personnel |

Une limite demeure : couper dans la seconde où namfoop enregistre peut vider le fichier en cours
d'écriture ([namfoop #573](https://github.com/cedricbou/namfoop/issues/573)). En attendant mieux, la
pédale garde une copie de chaque réglage, prise à chaque ouverture de namfoop, et remet celle d'un
fichier vide. Tu retrouves alors ce réglage tel qu'il était à la dernière ouverture.

## Mettre à jour

```sh
scripts/namfoop-protect off
sudo reboot
# mettre à jour, puis :
scripts/namfoop-protect on
sudo reboot
```

Les autres scripts refusent de modifier un système protégé, au lieu de laisser croire que c'est fait.

## Comment c'est fait, et pourquoi

- **Une superposition en mémoire.** Le noyau lance d'abord `namfoop-init`, qui laisse le disque du
  système en lecture seule et pose par-dessus une couche en mémoire (overlay). Les programmes croient
  écrire normalement.
- **Sans initramfs.** DietPi n'en utilise pas. En ajouter un aurait allongé le démarrage et créé un
  fichier de plus à régénérer à chaque noyau : c'est la voie du paquet `overlayroot`, écartée.
- **Pas un simple `ro` dans `fstab`.** Trop de programmes supposent qu'ils peuvent écrire.
- **En cas d'échec, on joue.** Si la couche ne peut pas être posée, le Pi démarre sans protection, et
  `status` le signale. Si la partition des sons manque, namfoop s'ouvre avec la copie d'origine, restée
  dans le système.
- **Une seconde au plus.** La partition des sons enregistre sur le disque chaque seconde, au lieu de
  toutes les cinq.
- **16 Gio pour le système**, ou la moitié d'un petit disque ; le reste pour tes sons.

## Revenir en arrière

- **Déverrouiller** : `scripts/namfoop-protect off`, puis redémarrer.
- **Tout ramener sur le système** : ensuite, `scripts/namfoop-protect revert`. Le disque reste partagé.
- **Le Pi ne démarre plus** : mettre le disque ou la carte dans un ordinateur, ouvrir `cmdline.txt` sur
  la petite partition, et effacer le morceau `init=…`. La version d'origine est à côté, dans
  `cmdline.txt.avant-protection`.
- Le partage du disque laisse son compte rendu sur la même partition : `namfoop-split.log`.
