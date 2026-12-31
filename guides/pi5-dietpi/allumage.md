# Allumer le Pi et jouer

Une fois ce réglage posé, le Pi se comporte comme une pédale : on l'allume, namfoop joue et s'affiche
en plein écran. Pas de connexion, pas de commande à taper.

**État** : essayé sur un Pi 5 de 8 Go (DietPi sur clé USB 3, noyau `6.18.65+rpt-rpi-v8-rt`, namfoop
v0.9.0, PreSonus AudioBox iTwo à 48 kHz, blocs de 48 échantillons) le 31 décembre 2026. Le premier
allumage, le menu, la carte débranchée puis rebranchée et l'allumage sans clavier marchent. namfoop se
lance 4,7 s après le noyau ; la première note vient une dizaine de secondes après le courant (estimé à
l'oreille). Ces temps sont ceux de la clé ; le Pi démarre aussi seul sur [NVMe](nvme.md), où ils restent à
mesurer. Restent à essayer : l'allumage sans écran et les coupures de courant (#11).

## L'installer

`scripts/namfoop-pi install` ([régler le Pi](regler.md)) le fait en dernière étape. À part :

```sh
scripts/namfoop-pi on ecran     # le pilote d'affichage
scripts/namfoop-boot on
sudo reboot
```

`scripts/namfoop-boot status` dit ce qui est posé et ce qui tourne.

## Le premier allumage

Il faut un clavier, cette fois-là. Le Pi enchaîne seul :

1. **La carte son.** Si elle n'est pas branchée, l'écran le demande et attend.
2. **L'assistant de namfoop.** Entrée avance d'une étape à l'autre, sauf à l'étape des entrées : la
   basse choisie, c'est **→** qui continue.
3. **La calibration.** Jouer fort pendant 15 secondes.
4. **Le jeu.** Sans aucun son importé, la basse passe telle quelle et les effets marchent.

Aux allumages suivants, le jeu s'ouvre directement, sur le dernier set.

## Le menu

Quitter namfoop (`q`) ouvre le menu : Jouer, Carte son, Calibrer ma basse, Pédalier MIDI, Éteindre.
**Sans réponse, le jeu reprend seul au bout de 30 secondes** : quitter par mégarde sur scène ne laisse
pas la basse muette.

## Ce qui se passe quand ça tourne mal

| Incident | Ce que fait le Pi |
| :--- | :--- |
| namfoop plante | il repart au bout d'une seconde |
| la carte son est débranchée | il repart dès qu'elle est rebranchée |
| la carte n'est pas là à l'allumage | l'écran le dit, et le jeu démarre dès qu'elle arrive |
| l'affichage plante, ou l'écran est débranché | le son continue, l'affichage revient seul |
| aucun écran, aucun clavier | namfoop joue quand même, si la carte est déjà réglée |

**Deux limites connues de namfoop v0.9.0** : un craquement peut laisser le son muet jusqu'à ce qu'on
quitte et relance (corrigé dans la version suivante) ; et une coupure de courant au moment précis d'un
enregistrement peut abîmer le fichier. Le système n'est pas encore protégé en écriture (#11).

## Comment c'est fait, et pourquoi

- **`namfoop-scene.service`** lance la session (`namfoop-session`) dans dtach, avec la priorité temps
  réel et la mémoire verrouillable. dtach garde un terminal ouvert même sans écran : l'affichage ne
  peut donc pas couper le son.
- **`namfoop-display.service`** ouvre cage (plein écran, sans bureau) et foot, un terminal aux vraies
  couleurs, qui rejoint la session. La taille des lettres suit la largeur de l'écran pour garder au
  moins 128 colonnes. Le pointeur de souris est transparent : un écran tactile s'annonce souvent aussi
  comme une souris, et une flèche resterait au milieu de l'écran.
- **seatd** donne l'écran et le clavier à cage : DietPi désactive logind, qui le ferait ailleurs.
- **Le surveillant de carte** : quand sa carte disparaît, namfoop v0.9.0 ne s'arrête pas, il reste
  ouvert et muet. La session le voit et le relance. Carte absente, elle attend 10 secondes avant de
  l'arrêter, le temps d'enregistrer un réglage en cours.
- **L'IR neutre** : namfoop v0.9.0 refuse de s'ouvrir sans aucun son. La session pose une impulsion
  fabriquée sur place, qui ne change pas le son, et la retire quand de vrais sons arrivent.

Le menu, dtach et foot sont provisoires : ils partiront quand namfoop aura son interface graphique.

## Régler autrement

Dans `/etc/default/namfoop-pedale`, une ligne par réglage, puis redémarrer :

```sh
MENU_SECONDS=60     # le menu attend plus longtemps
NAMFOOP_CPU=2       # un autre cœur pour le son
```

La disposition du clavier est celle du système : `dietpi-config`, Language/Regional Options.

## Rejoindre la session par SSH

```sh
/usr/local/lib/namfoop-install/namfoop-display attach
```

`Ctrl+\` en ressort sans rien arrêter. Les deux écrans montrent la même chose, à la taille du dernier
arrivé.

## Revenir en arrière

```sh
scripts/namfoop-boot off
scripts/namfoop-pi off ecran
sudo reboot
```

La console de connexion revient. Les paquets, les sons et les réglages de namfoop restent.

Si l'écran reste noir, `Ctrl+Alt+F2` ouvre une console de secours, et `sudo journalctl -b -u
namfoop-display -u namfoop-scene -t namfoop-session` dit ce qui s'est passé.
