# Herse

Terminal SSH dans le navigateur ou l'application Companion, vers les machines de votre réseau
local. L'accès passe par la connexion Home Assistant (Ingress) et le panneau est réservé aux
administrateurs. Aucun port n'est ouvert.

## Configuration

Onglet **Configuration** de l'add-on, option `hosts` :

```yaml
- name: Raspberry Pi
  host: 192.168.1.10
  port: 22
  user: pi
- name: PC 1
  host: 192.168.1.20
  port: 22
  user: anthony
```

Ces adresses restent dans Home Assistant, jamais dans le dépôt.

## Clé SSH

Au premier démarrage, l'add-on crée sa propre clé (ed25519) dans son stockage privé.
La clé publique s'affiche en bas du panneau Herse : ajoutez-la à `~/.ssh/authorized_keys`
sur chaque machine.

## Empreintes des machines

À la première connexion vers une machine, son empreinte est mémorisée. Si elle change
ensuite, la connexion est refusée (protection contre l'usurpation). Pour l'accepter de
nouveau, utilisez le bouton « Oublier l'empreinte » du panneau.

## Journal

Chaque connexion est écrite dans le journal de l'add-on : qui (utilisateur HA), vers quelle
machine, et la durée.
