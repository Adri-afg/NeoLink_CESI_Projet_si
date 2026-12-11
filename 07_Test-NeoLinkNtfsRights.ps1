<# 07 - Contrôle AGDLP des espaces partagés, sans rien corriger. Rapport : droit donné à un utilisateur, à tous,
   à un GG_ sans DL_, à un compte supprimé, et héritage coupé sans DL_. Lancement : toutes les 4 semaines.
   Cours : IT-Connect « Les boucles ForEach », « If, Else, ElseIf », « Exporter des données au format CSV ». #>
$ErrorActionPreference = "Stop"
Import-Module "$PSScriptRoot\NeoLink.psm1"
trap { Write-Journal "ERREUR" $_.Exception.Message; exit 1 }
$Racine = "D:\Donnees\Partages"
$UtilisateursDomaine = "$((Get-ADDomain).DomainSID)-513"
$Cache = @{}   # les mêmes groupes reviennent sur des centaines de dossiers : une requête AD par SID

$Anomalies = foreach ($Dossier in @(Get-Item $Racine) + @(Get-ChildItem $Racine -Directory -Recurse -Depth 1)) {
    $Acl = Get-Acl -Path $Dossier.FullName
    $ADesDL = $false
    # Règles explicites, lues en SID : un compte supprimé n'a plus de nom
    foreach ($Regle in $Acl.GetAccessRules($true, $false, [Security.Principal.SecurityIdentifier])) {
        $Sid = $Regle.IdentityReference.Value
        if (-not $Cache.ContainsKey($Sid)) { $Cache[$Sid] = Get-ADObject -Filter "objectSid -eq '$Sid'" }
        $Objet = $Cache[$Sid]
        # SYSTEM, Administrateurs... ne sont pas dans l'AD (pas de S-1-5-21) : normal, pas signalés
        $Probleme = $null
        if ($Sid -in "S-1-1-0", $UtilisateursDomaine) { $Probleme = "Droit donné à tous" }
        elseif (-not $Objet -and $Sid -like "S-1-5-21-*") { $Probleme = "Compte supprimé" }
        elseif ($Objet.ObjectClass -eq "user") { $Probleme = "Droit donné à un utilisateur" }
        elseif ($Objet.Name -like "GG_*") { $Probleme = "GG_ sans passer par un DL_" }
        elseif ($Objet.Name -like "DL_*") { $ADesDL = $true }
        if ($Probleme) {
            [PSCustomObject]@{ Dossier = $Dossier.FullName; Compte = "$($Objet.Name) $Sid"; Probleme = $Probleme }
        }
    }
    if ($Acl.AreAccessRulesProtected -and -not $ADesDL -and $Dossier.FullName -ne $Racine) {
        [PSCustomObject]@{ Dossier = $Dossier.FullName; Compte = "-"; Probleme = "Héritage coupé sans DL_" }
    }
}
Export-Rapport $Anomalies
Write-Journal "INFO" "$(@($Anomalies).Count) anomalie(s)"
