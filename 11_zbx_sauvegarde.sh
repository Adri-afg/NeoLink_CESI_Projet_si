#!/usr/bin/env bash
# Sauvegarde de la base Zabbix (SRV-ZBX01) vers NAS-BKP. La base est dans un volume Docker :
# si le disque meurt, toute la supervision est perdue. 7 jours en local, 60 sur le NAS.
# cron de svc-backup (groupe docker) : 15 2 * * * /opt/neolink/scripts/11_zbx_sauvegarde.sh
# Aucun mot de passe : base lue depuis le conteneur, NAS joint par une clé SSH limitée au dépôt (règle S2).
set -euo pipefail
local=/var/backups/zabbix
compose=/opt/zabbix/compose.yaml
fichier="$local/zabbix_$(date +%F_%H%M).dump"

journal() { logger -t zbx-sauvegarde "$1"; echo "$1"; }
# Sans ce trap, un échec sous cron ne laisserait aucune trace : Zabbix lit syslog
trap 'journal "ECHEC ligne $LINENO (code $?)"' ERR

mkdir -p "$local"
docker compose -f "$compose" exec -T zabbix-db pg_dump -U zabbix -d zabbix -Fc > "$fichier"
# pg_dump peut « réussir » sur une base vide : une vraie base Zabbix fait plusieurs Mo
taille=$(stat -c %s "$fichier")
[ "$taille" -ge 1000000 ] || { journal "ECHEC vidage trop petit ($taille octets)"; exit 1; }
cp "$compose" "$local/"   # suffit à redéployer ; le secret de la base reste sur le serveur

# sftp -b : mode lot, s'arrête avec une erreur au premier échec
sftp -b - -i ~/.ssh/id_ed25519_nas -o BatchMode=yes svc-zbx@10.10.15.10 <<FIN
put $fichier
put $local/compose.yaml
FIN

find "$local" -name 'zabbix_*.dump' -mtime +7 -delete
journal "OK $(basename "$fichier") ($((taille / 1048576)) Mo) envoyé sur le NAS"
