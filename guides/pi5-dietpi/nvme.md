# Installer le Pi sur un disque NVMe

Un NVMe vissé dans le boîtier remplace la clé USB ou la carte SD : rien ne dépasse, rien ne se
débranche sur scène. La latence du son n'y gagne rien, namfoop joue depuis la mémoire.

**État** : fait le 31 décembre 2026 sur un Pi 5 de 8 Go, boîtier Argon NEO 5 et son adaptateur NVMe,
Samsung MZVLB512HBJQ de 512 Go. Le Pi démarre dessus sans clé ni carte SD. Les commandes ci-dessous
reprennent ce qui a été fait, réécrites pour n'importe quel disque. Sous cette forme, seule l'étape 3 a
été rejouée, sur une copie de l'image.

**Tout le contenu du NVMe est effacé, sans retour possible.** Regarder d'abord ce qu'il contient.

## Avant de commencer

- Le Pi démarre déjà sur une clé USB ou une carte SD sous DietPi ([régler le Pi](regler.md)). Elle
  servira ensuite de secours.
- L'image DietPi du Pi 5, vérifiée (SHA-256) et décompressée, est sur le Pi : `/tmp/DietPi.img`.
- Tout se tape en `root` (`sudo -i`), dans la même session.

## 1. Reconnaître le disque

```sh
lsblk -o NAME,SIZE,MODEL,SERIAL,TRAN,MOUNTPOINTS
ls -l /dev/disk/by-id/ | grep nvme
findmnt -no SOURCE /          # le système en cours : ne doit pas être le NVMe
```

Prendre le nom complet, avec le numéro de série : il ne peut pas désigner un autre disque.

```sh
DISK=/dev/disk/by-id/nvme-MODELE_NUMERO-DE-SERIE
```

Aucune partie du NVMe ne doit avoir de point de montage.

## 2. Effacer et écrire

```sh
blkdiscard -f "$DISK"         # efface tout le disque
dd if=/tmp/DietPi.img of="$DISK" bs=4M conv=fsync status=progress
echo 3 > /proc/sys/vm/drop_caches
cmp -n "$(stat -c %s /tmp/DietPi.img)" /tmp/DietPi.img "$DISK" && echo identique
partprobe "$DISK"; udevadm settle
```

## 3. Lui donner ses propres identifiants

Deux disques écrits avec la même image portent les mêmes identifiants. Branchés ensemble, le Pi peut
démarrer sur l'un et ouvrir le système de l'autre. On change donc ceux du NVMe **avant** de redémarrer.

```sh
OLD_DISK=$(blkid -s PARTUUID -o value "$DISK-part2"); OLD_DISK=${OLD_DISK%-02}
OLD_ROOT=$(blkid -s UUID -o value "$DISK-part2")
OLD_BOOT=$(blkid -s UUID -o value "$DISK-part1")
NEW_DISK=$(od -An -N4 -tx4 /dev/urandom | tr -d ' ')
NEW_ROOT=$(cat /proc/sys/kernel/random/uuid)
NEW_BOOT=$(od -An -N4 -tx4 /dev/urandom | tr -d ' ' | tr a-f A-F)

sfdisk --disk-id "$DISK" "0x$NEW_DISK"
e2fsck -fp "$DISK-part2"
tune2fs -U "$NEW_ROOT" "$DISK-part2"
fatlabel -i "$DISK-part1" "$NEW_BOOT"

mkdir -p /mnt/nvme-boot /mnt/nvme-root
mount "$DISK-part1" /mnt/nvme-boot
mount "$DISK-part2" /mnt/nvme-root
sed -i "s/$OLD_DISK-02/$NEW_DISK-02/" /mnt/nvme-boot/cmdline.txt
sed -i "s/$OLD_ROOT/$NEW_ROOT/; s/$OLD_BOOT/${NEW_BOOT:0:4}-${NEW_BOOT:4:4}/" /mnt/nvme-root/etc/fstab
```

Vérifier que `cmdline.txt` et `fstab` citent les nouveaux identifiants, ceux que donne `blkid -p` pour
chaque partie. Régler ensuite `/mnt/nvme-boot/dietpi.txt` comme au premier essai (clavier, fuseau, nom,
mot de passe, clé SSH), puis :

```sh
umount /mnt/nvme-boot /mnt/nvme-root
```

## 4. Mettre le NVMe dans l'ordre de démarrage

Sur le Pi d'essai, l'ordre d'origine était `0xf41` : carte SD, puis USB. **Le NVMe n'y était pas.**
L'ordre se lit de droite à gauche : 1 carte SD, 4 USB, 6 NVMe, f recommencer.

```sh
rpi-eeprom-config > /root/eeprom.avant
sed 's/^BOOT_ORDER=.*/BOOT_ORDER=0xf416/' /root/eeprom.avant > /root/eeprom.nvme
grep -q '^PCIE_PROBE=' /root/eeprom.nvme || echo PCIE_PROBE=1 >> /root/eeprom.nvme
rpi-eeprom-config --apply /root/eeprom.nvme
reboot
```

- `0xf416` : NVMe, puis carte SD, puis USB.
- `PCIE_PROBE=1` : cherche le disque même si l'adaptateur ne s'annonce pas (norme HAT+). Posé par
  précaution ; l'essai sans lui n'a pas été fait.

Laisser la clé et le câble réseau branchés, et ne pas couper le courant. Au retour,
`findmnt -no SOURCE /` doit répondre `/dev/nvme0n1p2`. DietPi agrandit son espace et se met à jour seul.
Le Pi a une nouvelle identité SSH : l'ordinateur le signale à la première connexion.

## 5. Installer namfoop et reprendre ses réglages

`scripts/namfoop-pi install`, comme dans [régler le Pi](regler.md). Avant de redémarrer, copier depuis
l'ancien support, monté en lecture seule, les réglages (`~/.config/namfoop`) et la bibliothèque
(`/mnt/dietpi_userdata/namfoop/library`, où se trouve la calibration), avec `cp -a`.

Éteindre, retirer la clé, rallumer : le Pi doit ouvrir namfoop seul.

## Revenir en arrière, et le secours

**Garder la clé.** Le Pi y passe seul s'il ne trouve rien à démarrer sur le NVMe. Mais si le système du
NVMe démarre puis se bloque, la clé n'est pas essayée : il faut débrancher le NVMe pour démarrer dessus.

Pour revenir à l'ordre d'avant, tant que le Pi démarre :

```sh
sudo rpi-eeprom-config --apply /root/eeprom.avant
sudo reboot
```

Ce qui était sur le NVMe avant l'effacement ne revient pas.
