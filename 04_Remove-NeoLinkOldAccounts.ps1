<# 04 - Supprime les comptes de Desactives partis depuis plus de 90 jours (date écrite par le script 02).
   Sans date lisible : gardé et signalé. Erreur rattrapable : corbeille AD (180 jours). Lancement : chaque lundi.
   Cours : IT-Connect « If, Else, ElseIf », « Get-Date », « CmdletBinding() ». #>
[CmdletBinding(SupportsShouldProcess)]
param()
$ErrorActionPreference = "Stop"
Import-Module "$PSScriptRoot\NeoLink.psm1"
trap { Write-Journal "ERREUR" $_.Exception.Message; exit 1 }
# Dates AAAA-MM-JJ : l'ordre alphabétique est celui des dates, pas besoin de les convertir
$Limite = (Get-Date).AddDays(-90).ToString("yyyy-MM-dd")
$Comptes = Get-ADUser -SearchBase "OU=Desactives,$NeoLinkOU" -Filter "Enabled -eq `$false" -Properties Description
foreach ($Compte in $Comptes) {
    # « D.part » : le « é » peut être abîmé selon l'outil qui a écrit la description
    if ($Compte.Description -notmatch "D.part le (\d{4}-\d{2}-\d{2})") {
        Write-Journal "AVERT" "$($Compte.SamAccountName) : pas de date de départ lisible, gardé"
    }
    elseif ($Matches[1] -lt $Limite -and $PSCmdlet.ShouldProcess($Compte.SamAccountName, "Supprimer")) {
        Remove-ADUser -Identity $Compte -Confirm:$false
        Write-Journal "OK" "Supprimé : $($Compte.SamAccountName) (parti le $($Matches[1]))"
    }
}
