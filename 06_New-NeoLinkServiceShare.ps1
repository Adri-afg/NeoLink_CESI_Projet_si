<# 06 - Espace partagé AGDLP : dossier, groupes DL_<Nom>_M et _L, droits NTFS, partage caché avec ABE, dossier DFS.
   Lancement : à la main sur SRV-FIC01, compte adm1-. Ex. : -Nom Qualite -GroupeModif GG_Qualite -WhatIf
   Cours : workshop, exercice 3 ; IT-Connect « Créer un dossier », « Tester l'existence d'un élément ». #>
[CmdletBinding(SupportsShouldProcess)]
param([Parameter(Mandatory)] [ValidatePattern('^[A-Za-z0-9]+$')] [string]$Nom,
      [Parameter(Mandatory)] [string]$GroupeModif, [string]$GroupeLecture)
$ErrorActionPreference = "Stop"
Import-Module "$PSScriptRoot\NeoLink.psm1"
trap { Write-Journal "ERREUR" "$Nom : $($_.Exception.Message)"; exit 1 }
$Dossier = "D:\Donnees\Partages\$Nom"
$CheminDfs = "\\neolink.lan\Donnees\Services\$Nom"
Get-ADGroup -Identity $GroupeModif | Out-Null   # groupe absent : arrêt avant de créer quoi que ce soit
if (-not $PSCmdlet.ShouldProcess($Nom, "Créer l'espace partagé")) { return }

if (-not (Test-Path -Path $Dossier)) { New-Item -Path $Dossier -ItemType Directory | Out-Null }
$GroupesDL = foreach ($Droit in "M", "L") {   # [0] = modification, [1] = lecture
    $NomDL = "DL_$($Nom)_$Droit"
    if (-not (Get-ADGroup -Filter "Name -eq '$NomDL'")) {
        New-ADGroup -Name $NomDL -GroupScope DomainLocal -Path "OU=Groupes,$NeoLinkOU" -Description $CheminDfs
    }
    Get-ADGroup -Identity $NomDL
}
Add-ADGroupMember -Identity $GroupesDL[0] -Members $GroupeModif
if ($GroupeLecture) { Add-ADGroupMember -Identity $GroupesDL[1] -Members $GroupeLecture }
Set-DroitsNtfs $Dossier "*$($GroupesDL[0].SID):(OI)(CI)M", "*$($GroupesDL[1].SID):(OI)(CI)RX"

# Partage ouvert aux Utilisateurs authentifiés : la sécurité est dans le NTFS. Noms tirés des SID (langue).
$Admins = ([Security.Principal.SecurityIdentifier]"S-1-5-32-544").Translate([Security.Principal.NTAccount])
$Authentifies = ([Security.Principal.SecurityIdentifier]"S-1-5-11").Translate([Security.Principal.NTAccount])
if (-not (Get-SmbShare -Name "$Nom$" -ErrorAction SilentlyContinue)) {
    New-SmbShare -Name "$Nom$" -Path $Dossier -FullAccess $Admins.Value -ChangeAccess $Authentifies.Value `
        -FolderEnumerationMode AccessBased | Out-Null
}
if (-not (Get-DfsnFolder -Path $CheminDfs -ErrorAction SilentlyContinue)) {
    New-DfsnFolder -Path $CheminDfs -TargetPath "\\$env:COMPUTERNAME\$Nom$" | Out-Null
}
Write-Journal "OK" "Espace $Nom prêt : $CheminDfs"
