<# 08 - Page HTML hebdomadaire sur l'état des serveurs Windows, pour la direction. « À regarder » : disque
   sous 15 %, service arrêté, mise à jour de plus de 45 jours, ou injoignable. Lancement : chaque lundi.
   Cours : IT-Connect « 10 commandes pour administrer Windows » (Get-ComputerInfo, Get-HotFix). #>
$ErrorActionPreference = "Stop"
Import-Module "$PSScriptRoot\NeoLink.psm1"
trap { Write-Journal "ERREUR" $_.Exception.Message; exit 1 }
$Rapport = "\\neolink.lan\Donnees\Services\Direction\Rapports SI\etat_serveurs_$(Get-Date -Format yyyy-MM-dd).html"
$Serveurs = @{   # services critiques de chaque serveur (IAS = NPS, le RADIUS du VPN)
    "SRV-DC01"  = "NTDS", "DNS", "Netlogon", "DHCPServer", "W32Time"
    "SRV-DC02"  = "NTDS", "DNS", "Netlogon", "DHCPServer", "IAS"
    "SRV-FIC01" = "LanmanServer", "Dfs", "SrmSvc"
}

# Lancé sur les trois serveurs à la fois, par WinRM : seul flux d'administration ouvert par le pare-feu
$Resultats = @(Invoke-Command -ComputerName $Serveurs.Keys -ErrorAction SilentlyContinue -ScriptBlock {
    $MiseAJour = (Get-HotFix | Sort-Object -Property InstalledOn | Select-Object -Last 1).InstalledOn
    # Un service absent compte comme arrêté : il ne rend pas le service attendu
    $Arretes = ($using:Serveurs)[$env:COMPUTERNAME] |
        Where-Object { (Get-Service -Name $_ -ErrorAction SilentlyContinue).Status -ne "Running" }
    $Libre = Get-Volume | Where-Object { $_.DriveType -eq "Fixed" -and $_.DriveLetter } |
        ForEach-Object { [math]::Round($_.SizeRemaining / $_.Size * 100) }
    $Plein = ($Libre | Measure-Object -Minimum).Minimum -lt 15
    [PSCustomObject]@{
        "À regarder"           = if ($Plein -or $Arretes -or $MiseAJour -lt (Get-Date).AddDays(-45)) { "OUI" }
        "Espace libre (%)"     = $Libre -join " / "
        "Services arrêtés"     = $Arretes -join ", "
        "Dernière mise à jour" = "{0:dd/MM/yyyy}" -f $MiseAJour
        "Dernier démarrage"    = "{0:dd/MM/yyyy}" -f (Get-ComputerInfo -Property OsLastBootUpTime).OsLastBootUpTime
    }
})
foreach ($Serveur in $Serveurs.Keys | Where-Object { $_ -notin $Resultats.PSComputerName }) {
    $Resultats += [PSCustomObject]@{ PSComputerName = $Serveur; "À regarder" = "OUI : injoignable" }
}
# Select-Object fixe les colonnes : ConvertTo-Html les prend sur la 1re ligne, qui peut être un serveur injoignable
$Resultats | Sort-Object -Property "À regarder" -Descending |
    Select-Object @{ expression = { $_.PSComputerName }; label = "Serveur" }, "À regarder", "Espace libre (%)", `
        "Services arrêtés", "Dernière mise à jour", "Dernier démarrage" |
    ConvertTo-Html -Title "État des serveurs NeoLink" -PreContent "<h2>État des serveurs - $(Get-Date)</h2>" |
    Out-File -FilePath $Rapport -Encoding UTF8
Write-Journal "OK" "Rapport créé : $Rapport"
