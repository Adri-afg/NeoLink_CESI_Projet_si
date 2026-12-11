<# 02 - Départ : compte désactivé, retiré de ses groupes, rangé dans Desactives, dossier personnel archivé.
   Lancement : à la main, le jour du départ, par GA_Gestion_Comptes.
   Cours : workshop, exercices 8 et 9 ; IT-Connect « Test-Path », « Copy-Item », « Try-Catch ». #>
[CmdletBinding(SupportsShouldProcess)]
param([Parameter(Mandatory)] [string]$Login)
$ErrorActionPreference = "Stop"
Import-Module "$PSScriptRoot\NeoLink.psm1"
trap { Write-Journal "ERREUR" "$Login : $($_.Exception.Message)"; exit 1 }
$Compte = Get-ADUser -Identity $Login -Properties MemberOf
Write-Journal "INFO" "$Login : groupes avant départ (pour revenir en arrière) : $($Compte.MemberOf -join ' | ')"
if (-not $PSCmdlet.ShouldProcess($Login, "Traiter le départ")) { return }

Disable-ADAccount -Identity $Compte
Set-ADUser -Identity $Compte -Description "Départ le $(Get-Date -Format yyyy-MM-dd)"   # date lue par le script 04
if ($Compte.MemberOf) {
    Remove-ADPrincipalGroupMembership -Identity $Compte -MemberOf $Compte.MemberOf -Confirm:$false
}
Move-ADObject -Identity $Compte -TargetPath "OU=Desactives,$NeoLinkOU"
# Move-Item ne passe pas d'un partage à l'autre. Si la copie échoue, le trap arrête tout avant la suppression.
$Dossier = "\\SRV-FIC01\Utilisateurs$\$Login"
if (Test-Path -Path $Dossier) {
    Copy-Item -Path $Dossier -Destination "\\SRV-FIC01\Archives$\Departs\$Login" -Recurse -Force
    Remove-Item -Path $Dossier -Recurse -Force
}
Write-Journal "OK" "$Login : désactivé, retiré de ses groupes, rangé dans Desactives, dossier archivé"
Write-Host "Penser à révoquer le certificat VPN dans pfSense."
