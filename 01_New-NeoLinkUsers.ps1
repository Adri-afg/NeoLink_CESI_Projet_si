<# 01 - Arrivées d'après le CSV des RH (Prenom;Nom;Service;FinContrat JJ/MM/AAAA) : compte, groupes, dossier.
   Lancement : à la main, par GA_Gestion_Comptes, d'abord avec -WhatIf.
   Cours : workshop, exercices 4 à 10 ; IT-Connect « Lire un fichier CSV », « ForEach », « Try-Catch ». #>
[CmdletBinding(SupportsShouldProcess)]
param([Parameter(Mandatory)] [string]$CheminCsv)
$ErrorActionPreference = "Stop"
Import-Module "$PSScriptRoot\NeoLink.psm1"
trap { Write-Journal "ERREUR" $_.Exception.Message; exit 1 }
$Services = "Direction", "RH", "Comptabilite", "Commerce", "BureauEtudes", "Support", "Informatique", "Atelier"
$Lignes = Import-Csv -Path $CheminCsv -Delimiter ";" -Encoding UTF8
# Tout vérifier avant de créer : pas de lot à moitié créé
$Inconnus = $Lignes.Service | Where-Object { $_ -notin $Services }
if ($Inconnus) { throw "Service(s) inconnu(s) : $Inconnus. Rien n'a été créé." }

$Resultats = foreach ($Ligne in $Lignes) {
    $Login = New-NeoLinkLogin $Ligne.Prenom $Ligne.Nom
    $Etat = "OK"
    try {
        $OU = "OU=$($Ligne.Service),OU=Utilisateurs,OU=Siege,$NeoLinkOU"
        if ($Ligne.Service -eq "Atelier") { $OU = "OU=Utilisateurs,OU=Atelier,$NeoLinkOU" }
        # ParseExact : Parse suivrait la langue du serveur. +1 jour : l'AD fait expirer au début du jour indiqué.
        $Fin = if ($Ligne.FinContrat) { [datetime]::ParseExact($Ligne.FinContrat, "dd/MM/yyyy", $null) }
        if ($Fin) { $Fin = $Fin.AddDays(1) }
        if ($PSCmdlet.ShouldProcess($Login, "Créer le compte dans $OU")) {
            $Compte = New-ADUser -Name $Login -SamAccountName $Login -UserPrincipalName "$Login@neolink.lan" `
                -GivenName $Ligne.Prenom -Surname $Ligne.Nom -DisplayName "$($Ligne.Prenom) $($Ligne.Nom)" `
                -Department $Ligne.Service -Path $OU -AccountPassword (New-MotDePasse) -Enabled $true `
                -ChangePasswordAtLogon $true -AccountExpirationDate $Fin -PassThru
            Add-ADPrincipalGroupMembership -Identity $Compte -MemberOf "GG_$($Ligne.Service)", "GG_Tous"
            # Cible de la redirection des dossiers, ouverte au seul salarié (workshop, exercice 8)
            $Dossier = "\\SRV-FIC01\Utilisateurs$\$Login"
            if (-not (Test-Path -Path $Dossier)) { New-Item -Path $Dossier -ItemType Directory | Out-Null }
            Set-DroitsNtfs $Dossier "*$($Compte.SID):(OI)(CI)M"
            Write-Journal "OK" "Compte créé : $Login (GG_$($Ligne.Service), dossier $Dossier)"
        }
    }
    catch {
        $Etat = "ERREUR : $($_.Exception.Message)"   # les autres lignes continuent (workshop, exercice 10)
        Write-Journal "ERREUR" "$Login : $($_.Exception.Message)"
    }
    [PSCustomObject]@{ Prenom = $Ligne.Prenom; Nom = $Ligne.Nom; Login = $Login; Etat = $Etat }
}
Export-Rapport $Resultats
