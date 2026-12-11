<# Ce qui se répète dans les scripts NeoLink : journal, rapports CSV, login, mot de passe, droits NTFS.
   Chargé par chaque script avec Import-Module ; signé comme eux (AllSigned).
   Cours : workshop, exercice 9 ; IT-Connect « Les modules PowerShell », « Créer sa première fonction ». #>
Add-Type -AssemblyName System.Web
$NeoLinkOU = "OU=NEOLINK,DC=neolink,DC=lan"

# Logs\<script>.log, au format du workshop : 2026-06-15 10:42 - OK - Compte créé : marie.durand
function Write-Journal {
    param([string]$Etat, [string]$Message)
    $Script = [IO.Path]::GetFileNameWithoutExtension($MyInvocation.PSCommandPath)
    $Ligne = "$(Get-Date -Format 'yyyy-MM-dd HH:mm') - $Etat - $Message"
    Add-Content -Path "$PSScriptRoot\Logs\$Script.log" -Value $Ligne -Encoding UTF8
    Write-Host $Ligne
}
# Rapports\<script>_<date>.csv ; « ; » pour qu'Excel en français ouvre le fichier en colonnes
function Export-Rapport {
    param($Donnees)
    $Script = [IO.Path]::GetFileNameWithoutExtension($MyInvocation.PSCommandPath)
    $Chemin = "$PSScriptRoot\Rapports\$($Script)_$(Get-Date -Format 'yyyy-MM-dd_HHmm').csv"
    $Donnees | Export-Csv -Path $Chemin -NoTypeInformation -Delimiter ";" -Encoding UTF8
}
# « Hélène Le Gall » -> helene.legall (FormD sépare les accents), puis helene.legall2... ; 20 caractères au plus
function New-NeoLinkLogin {
    param([string]$Prenom, [string]$Nom)
    $Base = "$Prenom.$Nom".ToLower().Normalize("FormD") -replace "[^a-z0-9.-]", ""
    $Base = $Base.Substring(0, [math]::Min(18, $Base.Length))
    $Login = $Base
    $Numero = 2
    while (Get-ADUser -Filter "SamAccountName -eq '$Login'") {
        $Login = "$Base$Numero"
        $Numero++
    }
    $Login
}
# Connu de personne : le support le réinitialise devant le salarié. « Aa1 » : classes exigées par la stratégie.
function New-MotDePasse {
    $Aleatoire = [System.Web.Security.Membership]::GeneratePassword(24, 4) + "Aa1"
    ConvertTo-SecureString -String $Aleatoire -AsPlainText -Force
}
# Héritage coupé, Admins et SYSTEM en contrôle total, + $Droits. Par SID : un compte neuf n'est pas encore répliqué
function Set-DroitsNtfs {
    param([string]$Dossier, [string[]]$Droits)
    icacls $Dossier /inheritance:r /grant:r "*S-1-5-32-544:(OI)(CI)F" "*S-1-5-18:(OI)(CI)F" $Droits | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "icacls a échoué sur $Dossier" }
}
Export-ModuleMember -Function * -Variable NeoLinkOU
