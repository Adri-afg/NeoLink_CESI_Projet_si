<# 05 - Membres des groupes d'administration ; ajouts et retraits depuis la liste précédente, dans le journal.
   L'alerte Zabbix voit l'ajout en direct ; ici, la liste complète (membres indirects) et un an d'historique.
   Lancement : chaque jour (svc-scripts$). Cours : IT-Connect « Compare-Object », « Exporter / Lire un CSV ». #>
$ErrorActionPreference = "Stop"
Import-Module "$PSScriptRoot\NeoLink.psm1"
trap { Write-Journal "ERREUR" $_.Exception.Message; exit 1 }
$Historique = "$PSScriptRoot\Rapports\05_Get-NeoLinkAdminGroups_*.csv"
# Par SID : les noms changent avec la langue. Admins du domaine (512), du schéma (518), de l'entreprise (519),
# Administrateurs (544). shortcut: forêt à un seul domaine, à revoir si on ajoute un domaine
$Sid = (Get-ADDomain).DomainSID.Value
$Groupes = "$Sid-512", "$Sid-518", "$Sid-519", "S-1-5-32-544" | ForEach-Object { Get-ADGroup -Identity $_ }
$Groupes += Get-ADGroup -Filter "Name -like 'GA_*'"
$Membres = foreach ($Groupe in $Groupes) {
    Get-ADGroupMember -Identity $Groupe -Recursive |
        Select-Object @{ expression = { $Groupe.Name }; label = "Groupe" }, SamAccountName
}

$Precedent = Get-ChildItem -Path $Historique | Sort-Object -Property Name | Select-Object -Last 1
Export-Rapport $Membres
if ($Precedent) {
    $Avant = Import-Csv -Path $Precedent.FullName -Delimiter ";" -Encoding UTF8
    foreach ($Ecart in Compare-Object @($Avant) @($Membres) -Property Groupe, SamAccountName) {
        if ($Ecart.SideIndicator -eq "=>") { $Etat = "AJOUT" } else { $Etat = "RETRAIT" }
        Write-Journal $Etat "$($Ecart.SamAccountName) dans $($Ecart.Groupe)"
    }
}
Get-ChildItem -Path $Historique | Where-Object { $_.LastWriteTime -lt (Get-Date).AddDays(-365) } | Remove-Item
