# Herse

![Supports aarch64 Architecture][aarch64-shield]
![Supports amd64 Architecture][amd64-shield]

Bastion SSH pour le réseau local, dans Home Assistant : terminal SSH dans le navigateur ou
l'application Companion, via Ingress, réservé aux administrateurs.

Le code est développé dans [k0s1nski/herse](https://github.com/k0s1nski/herse). Sa CI
recopie `addon/` ici à chaque push sur `main` ; la CI de ce dépôt incrémente alors la
version, complète `CHANGELOG.md` et publie `ghcr.io/k0s1nski/addon-herse`, comme pour
dnsmasqdhcp. Ne pas modifier les autres fichiers de ce dossier à la main : ils seraient
écrasés à la prochaine recopie.

[aarch64-shield]: https://img.shields.io/badge/aarch64-yes-green.svg
[amd64-shield]: https://img.shields.io/badge/amd64-yes-green.svg
