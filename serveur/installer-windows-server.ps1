# NEADESK — installation du serveur (hbbs + hbbr) sur Windows Server 2025 / 2022 / Windows 10-11.
#
# Utilisation, sur le serveur : clic droit sur INSTALLER-SERVEUR.cmd → « Exécuter en tant qu'administrateur ».
# (ou, dans PowerShell administrateur : powershell -ExecutionPolicy Bypass -File installer-windows-server.ps1)
#
# Ce que fait le script :
#   1. télécharge les programmes officiels et libres de rustdesk-server ;
#   2. les installe dans C:\NeaDesk-serveur ;
#   3. crée deux tâches qui démarrent avec Windows (sans ouvrir de session)
#      et relancent le programme s'il s'arrête ;
#   4. ouvre les ports dans le pare-feu Windows ;
#   5. affiche l'adresse du serveur et la clé à mettre dans NEADESK.
#
# Garder la même clé que l'ancien serveur : posez id_ed25519 et id_ed25519.pub
# à côté de ce script AVANT de le lancer. Les appareils déjà réglés continueront de marcher.
#
# Désinstaller : ajoutez -Desinstaller

param([switch]$Desinstaller)

$ErrorActionPreference = 'Stop'
$Version = '1.1.16'
$Dossier = 'C:\NeaDesk-serveur'
$Programmes = @('hbbs', 'hbbr')

$admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
    [Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $admin) {
    Write-Host "Lancez ce script en tant qu'administrateur." -ForegroundColor Red
    exit 1
}

function Supprimer-Taches {
    foreach ($p in $Programmes) {
        $nom = "NEADESK $p"
        if (Get-ScheduledTask -TaskName $nom -ErrorAction SilentlyContinue) {
            Stop-ScheduledTask -TaskName $nom -ErrorAction SilentlyContinue
            Unregister-ScheduledTask -TaskName $nom -Confirm:$false
        }
        Get-Process $p -ErrorAction SilentlyContinue | Stop-Process -Force
    }
}

if ($Desinstaller) {
    Supprimer-Taches
    Get-NetFirewallRule -DisplayName 'NEADESK serveur*' -ErrorAction SilentlyContinue | Remove-NetFirewallRule
    Write-Host "Serveur NEADESK arrêté et désinstallé. Le dossier $Dossier (avec la clé) est conservé." -ForegroundColor Green
    exit 0
}

Write-Host '==> Arrêt d''une éventuelle ancienne installation'
Supprimer-Taches

Write-Host "==> Téléchargement de rustdesk-server $Version"
New-Item -ItemType Directory -Force -Path $Dossier | Out-Null
$tmp = Join-Path $env:TEMP "neadesk-serveur-$([guid]::NewGuid())"
New-Item -ItemType Directory -Path $tmp | Out-Null
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$zip = Join-Path $tmp 'serveur.zip'
Invoke-WebRequest -UseBasicParsing -OutFile $zip `
    -Uri "https://github.com/rustdesk/rustdesk-server/releases/download/$Version/rustdesk-server-windows-x86_64-unsigned.zip"
Expand-Archive -Path $zip -DestinationPath $tmp -Force
foreach ($p in $Programmes) {
    Copy-Item (Join-Path $tmp "x86_64\$p.exe") $Dossier -Force
}
Remove-Item $tmp -Recurse -Force

# Reprendre la clé de l'ancien serveur si elle est fournie à côté du script.
foreach ($f in @('id_ed25519', 'id_ed25519.pub')) {
    $source = Join-Path $PSScriptRoot $f
    if ((Test-Path $source) -and -not (Test-Path (Join-Path $Dossier $f))) {
        Copy-Item $source $Dossier
        Write-Host "    clé reprise : $f"
    }
}

Write-Host '==> Création des tâches de démarrage automatique'
foreach ($p in $Programmes) {
    $exe = Join-Path $Dossier "$p.exe"
    # Boucle : si le programme s'arrête, il est relancé 5 secondes plus tard.
    $commande = "while (`$true) { & '$exe'; Start-Sleep -Seconds 5 }"
    $action = New-ScheduledTaskAction -Execute 'powershell.exe' `
        -Argument "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -Command `"$commande`"" `
        -WorkingDirectory $Dossier
    $declencheur = New-ScheduledTaskTrigger -AtStartup
    $compte = New-ScheduledTaskPrincipal -UserId 'SYSTEM' -LogonType ServiceAccount -RunLevel Highest
    $reglages = New-ScheduledTaskSettingsSet -ExecutionTimeLimit ([TimeSpan]::Zero) `
        -RestartCount 999 -RestartInterval (New-TimeSpan -Minutes 1) -StartWhenAvailable `
        -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries
    Register-ScheduledTask -TaskName "NEADESK $p" -Action $action -Trigger $declencheur `
        -Principal $compte -Settings $reglages -Description "Serveur NEADESK ($p)" | Out-Null
    Start-ScheduledTask -TaskName "NEADESK $p"
}

Write-Host '==> Ouverture des ports dans le pare-feu Windows'
Get-NetFirewallRule -DisplayName 'NEADESK serveur*' -ErrorAction SilentlyContinue | Remove-NetFirewallRule
New-NetFirewallRule -DisplayName 'NEADESK serveur TCP' -Direction Inbound -Action Allow `
    -Protocol TCP -LocalPort '21115-21119' -Profile Any | Out-Null
New-NetFirewallRule -DisplayName 'NEADESK serveur UDP' -Direction Inbound -Action Allow `
    -Protocol UDP -LocalPort 21116 -Profile Any | Out-Null

# hbbs crée la paire de clés au premier démarrage.
$cle = Join-Path $Dossier 'id_ed25519.pub'
for ($i = 0; $i -lt 20 -and -not (Test-Path $cle); $i++) { Start-Sleep -Seconds 1 }

$ipLocale = (Get-NetIPAddress -AddressFamily IPv4 |
    Where-Object { $_.IPAddress -notlike '127.*' -and $_.IPAddress -notlike '169.254.*' } |
    Select-Object -First 1).IPAddress
try { $ipPublique = (Invoke-RestMethod -UseBasicParsing -TimeoutSec 5 'https://api.ipify.org') }
catch { $ipPublique = 'inconnue' }
$valeurCle = if (Test-Path $cle) { (Get-Content $cle -Raw).Trim() } else { 'pas encore créée' }
$enMarche = ($Programmes | Where-Object { Get-Process $_ -ErrorAction SilentlyContinue }).Count

Write-Host ''
Write-Host '============================================================' -ForegroundColor Green
Write-Host " Serveur NEADESK installé ($enMarche/2 programmes en marche)." -ForegroundColor Green
Write-Host ''
Write-Host " Adresse IP locale   : $ipLocale"
Write-Host " Adresse IP publique : $ipPublique"
Write-Host " Clé publique        : $valeurCle"
Write-Host ''
Write-Host ' Ports à ouvrir sur la box : TCP 21115 à 21119 et UDP 21116'
Write-Host " Dossier du serveur  : $Dossier  (sauvegardez id_ed25519 : c'est la clé)"
Write-Host '============================================================' -ForegroundColor Green
