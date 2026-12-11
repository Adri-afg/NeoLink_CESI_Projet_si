<# 10 - Crée sur SRV-FIC01 les dossiers Logs et Rapports et les tâches planifiées des scripts de contrôle, sous le
   gMSA svc-scripts$ (l'AD change son mot de passe, personne ne le connaît). Lancement : une fois, compte adm1-.
   Prérequis (adm0-) : New-ADServiceAccount svc-scripts ... ; puis Install-ADServiceAccount svc-scripts.
   Cours : workshop, exercice 3 ; IT-Connect « Créer un dossier », « Stratégie d'exécution », « Signer un script ».
#>
$ErrorActionPreference = "Stop"
$Racine = "D:\Scripts"
foreach ($Dossier in "$Racine\Logs", "$Racine\Rapports") {
    if (-not (Test-Path -Path $Dossier)) { New-Item -Path $Dossier -ItemType Directory | Out-Null }
}
if (-not [Diagnostics.EventLog]::SourceExists("NeoLink-Scripts")) {   # pour l'événement 9001 du script 09
    New-EventLog -LogName Application -Source "NeoLink-Scripts"
}

$Lundi = @{ Weekly = $true; DaysOfWeek = "Monday" }
$Heures = "09:00", "13:00", "17:00", "21:00"
$Taches = @{
    "09_Test-NeoLinkBackup.ps1"        = $Heures | ForEach-Object { New-ScheduledTaskTrigger -Daily -At $_ }
    "05_Get-NeoLinkAdminGroups.ps1"    = New-ScheduledTaskTrigger -Daily -At 07:00
    "08_Get-NeoLinkServerReport.ps1"   = New-ScheduledTaskTrigger @Lundi -At 07:00
    "04_Remove-NeoLinkOldAccounts.ps1" = New-ScheduledTaskTrigger @Lundi -At 06:00
    "07_Test-NeoLinkNtfsRights.ps1"    = New-ScheduledTaskTrigger @Lundi -WeeksInterval 4 -At 06:00
    "03_Find-NeoLinkInactiveUsers.ps1" = New-ScheduledTaskTrigger @Lundi -WeeksInterval 4 -At 06:30
}
# gMSA : LogonType Password = mot de passe récupéré dans l'AD ; pas de -ExecutionPolicy Bypass (GPO AllSigned)
$Compte = New-ScheduledTaskPrincipal -UserId "NEOLINK\svc-scripts$" -LogonType Password
foreach ($Script in $Taches.Keys) {
    $Action = New-ScheduledTaskAction -Execute "powershell.exe" -Argument "-NoProfile -File `"$Racine\$Script`""
    Register-ScheduledTask -TaskPath "\NeoLink\" -TaskName $Script -Action $Action -Trigger $Taches[$Script] `
        -Principal $Compte -Force | Out-Null
}
