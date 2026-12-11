<# 09 - Contrôle des sauvegardes Windows Server Backup, une heure après chacune (8, 12, 16 et 20 h : RPO 4 h).
   Signalé : pas de réussite depuis 3 h, et tout échec depuis le contrôle précédent (sinon un échec de 22 h
   serait masqué par la réussite de 8 h). Problème -> événement 9001 lu par Zabbix (pas de mail).
   Lancement : 9, 13, 17 et 21 h (svc-scripts$). Cours : IT-Connect « Get-Date », « ForEach », « If ». #>
$ErrorActionPreference = "Stop"
Import-Module "$PSScriptRoot\NeoLink.psm1"
trap { Write-Journal "ERREUR" $_.Exception.Message; exit 1 }
$Limite = (Get-Date).AddHours(-3)
# shortcut: fenêtre déduite des horaires de la tâche (21 h -> 9 h, puis 4 h), à revoir s'ils changent
$Depuis = (Get-Date).AddHours($(if ((Get-Date).Hour -lt 12) { -12 } else { -4 }))
$IdsEchec = 5, 8, 9, 17, 22, 49, 50, 52, 517, 518, 521, 527, 528, 544, 545, 546, 561, 564, 612   # 4 = réussite

$Problemes = foreach ($Serveur in "SRV-DC01", "SRV-DC02", "SRV-FIC01") {
    # Serveur injoignable ou journal illisible : aucun événement, donc signalé « pas de réussite »
    $Evenements = Get-WinEvent -ComputerName $Serveur -ErrorAction SilentlyContinue `
        -FilterHashtable @{ LogName = "Microsoft-Windows-Backup"; StartTime = (Get-Date).AddDays(-7) }
    $DerniereReussite = $Evenements | Where-Object { $_.Id -eq 4 } | Select-Object -First 1   # plus récent d'abord
    $Echecs = @($Evenements | Where-Object { $_.Id -in $IdsEchec -and $_.TimeCreated -gt $Depuis })
    if (-not $DerniereReussite -or $DerniereReussite.TimeCreated -lt $Limite) {
        "$Serveur : pas de sauvegarde réussie depuis 3 h (dernière : $($DerniereReussite.TimeCreated))"
    }
    if ($Echecs) { "$Serveur : $($Echecs.Count) échec(s) depuis le dernier contrôle" }
}
if (-not $Problemes) {
    Write-Journal "OK" "Sauvegardes à jour"
    exit 0
}
$Problemes | ForEach-Object { Write-Journal "ERREUR" $_ }
Write-EventLog -LogName Application -Source "NeoLink-Scripts" -EventId 9001 -EntryType Error `
    -Message ($Problemes -join "`r`n")
exit 1   # visible dans l'historique de la tâche planifiée
