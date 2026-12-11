#!/usr/bin/env bash
# Contrôle de SRV-ZBX01 : personne ne surveille Zabbix, et un Zabbix arrêté ne peut pas alerter sur
# sa propre panne. Alerte dans syslog (tag zbx-controle) si un disque dépasse 85 % ou si un conteneur
# ne tourne pas ; relance une fois un conteneur arrêté. Code retour 1 = au moins une anomalie.
# cron de svc-backup : */10 * * * * /opt/neolink/scripts/12_zbx_controle.sh
set -uo pipefail   # pas de -e : une anomalie ne doit pas empêcher les contrôles suivants
seuil=${1:-85}
compose=/opt/zabbix/compose.yaml
anomalie=0
alerte() { logger -t zbx-controle -p user.warning "$1"; echo "ALERTE : $1"; anomalie=1; }

# squashfs (snaps) et efivarfs (UEFI) sont toujours « pleins à 100 % » : fausses alertes
while read -r point pourcent; do
    [ "${pourcent%\%}" -ge "$seuil" ] && alerte "disque $point plein à $pourcent"
done < <(df --output=target,pcent -x tmpfs -x devtmpfs -x overlay -x squashfs -x efivarfs | tail -n +2)

for c in zabbix-db zabbix-server zabbix-web; do
    etat=$(docker compose -f "$compose" ps --format '{{.State}}' "$c" 2>/dev/null)
    case "$etat" in
        running) ;;
        restarting) alerte "$c redémarre en boucle : voir docker compose logs $c" ;;   # le relancer n'y changerait rien
        *) alerte "$c arrêté (${etat:-absent}), relance"
           docker compose -f "$compose" up -d "$c" >/dev/null 2>&1 || alerte "relance de $c impossible" ;;
    esac
done
exit $anomalie
