<# 03 - Comptes sans connexion depuis 90 jours : rapport. -Desactiver les désactive, après lecture du rapport
   (un congé long n'est pas un départ). Lancement : toutes les 4 semaines (svc-scripts$) ; -Desactiver à la main.
   Cours : IT-Connect « Get-Date », « Exporter des données au format CSV », « Les boucles ForEach ». #>
[CmdletBinding(SupportsShouldProcess)]
param([switch]$Desactiver)
$ErrorActionPreference = "Stop"
Import-Module "$PSScriptRoot\NeoLink.psm1"
trap { Write-Journal "ERREUR" $_.Exception.Message; exit 1 }
$Limite = (Get-Date).AddDays(-90)
# whenCreated : un arrivant pas encore venu n'est pas inactif. LastLogonDate vide (jamais connecté) = ancien.
$Inactifs = foreach ($OU in "Siege", "Atelier", "Externes") {
    Get-ADUser -SearchBase "OU=$OU,$NeoLinkOU" -Filter "Enabled -eq `$true" -Properties LastLogonDate,whenCreated |
        Where-Object { $_.whenCreated -lt $Limite -and $_.LastLogonDate -lt $Limite }
}
Export-Rapport ($Inactifs | Select-Object SamAccountName, Name, LastLogonDate, whenCreated)
Write-Journal "INFO" "$(@($Inactifs).Count) compte(s) inactif(s)"
if ($Desactiver -and $PSCmdlet.ShouldProcess("$(@($Inactifs).Count) compte(s)", "Désactiver")) {
    $Inactifs | Disable-ADAccount
    Write-Journal "OK" "Désactivés : $($Inactifs.SamAccountName -join ', ')"
}
