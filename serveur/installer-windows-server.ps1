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
# Sécurité :
#   - le fichier téléchargé est vérifié (empreinte SHA-256) avant d'être utilisé ;
#   - seuls les appareils qui ont la clé du serveur peuvent l'utiliser (option -k) ;
#   - le serveur tourne avec le compte limité « Service local », pas en administrateur ;
#   - le dossier (et la clé privée) n'est lisible que par les administrateurs et ce compte ;
#   - seuls les ports utiles sont ouverts (TCP 21115-21117, UDP 21116).
#
# Garder la même clé que l'ancien serveur : posez id_ed25519 et id_ed25519.pub
# à côté de ce script AVANT de le lancer. Les appareils déjà réglés continueront de marcher.
#
# Désinstaller : ajoutez -Desinstaller

param([switch]$Desinstaller)

$ErrorActionPreference = 'Stop'
$Version = '1.1.16'
# Empreinte du fichier officiel rustdesk-server-windows-x86_64-unsigned.zip (version 1.1.16).
$Sha256 = 'B865A3A62FC8755B45480C508F1C4871C3338590408DDA8C58C7E9C373B7ADB0'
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
# Droits du dossier : administrateurs et SYSTEM (contrôle total), Service local (modification),
# personne d'autre. Les SID évitent les noms traduits (Administrateurs / Administrators).
icacls $Dossier /inheritance:r /grant:r '*S-1-5-32-544:(OI)(CI)F' '*S-1-5-18:(OI)(CI)F' '*S-1-5-19:(OI)(CI)M' | Out-Null
$tmp = Join-Path $env:TEMP "neadesk-serveur-$([guid]::NewGuid())"
New-Item -ItemType Directory -Path $tmp | Out-Null
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$zip = Join-Path $tmp 'serveur.zip'
Invoke-WebRequest -UseBasicParsing -OutFile $zip `
    -Uri "https://github.com/rustdesk/rustdesk-server/releases/download/$Version/rustdesk-server-windows-x86_64-unsigned.zip"
$empreinte = (Get-FileHash -Algorithm SHA256 $zip).Hash
if ($empreinte -ne $Sha256) {
    Remove-Item $tmp -Recurse -Force
    Write-Host "Fichier téléchargé non conforme (empreinte $empreinte). Installation annulée." -ForegroundColor Red
    exit 1
}
Write-Host '    empreinte SHA-256 vérifiée'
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

# Les fichiers copiés reprennent les droits restreints du dossier.
icacls "$Dossier\*" /reset /T /Q | Out-Null

Write-Host '==> Création des tâches de démarrage automatique'
$ServiceLocal = ([Security.Principal.SecurityIdentifier]'S-1-5-19').Translate([Security.Principal.NTAccount]).Value
foreach ($p in $Programmes) {
    $exe = Join-Path $Dossier "$p.exe"
    # Boucle : si le programme s'arrête, il est relancé 5 secondes plus tard.
    # -k _ : refuse les appareils qui n'ont pas la clé de ce serveur.
    $commande = "while (`$true) { & '$exe' -k _; Start-Sleep -Seconds 5 }"
    $action = New-ScheduledTaskAction -Execute 'powershell.exe' `
        -Argument "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -Command `"$commande`"" `
        -WorkingDirectory $Dossier
    $declencheur = New-ScheduledTaskTrigger -AtStartup
    # Compte limité « Service local » (S-1-5-19) : pas de droits administrateur.
    # Son nom dépend de la langue de Windows (NT AUTHORITY\LOCAL SERVICE en anglais,
    # AUTORITE NT\SERVICE LOCAL en français) : on le retrouve à partir de son SID.
    $compte = New-ScheduledTaskPrincipal -UserId $ServiceLocal -LogonType ServiceAccount -RunLevel Limited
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
    -Protocol TCP -LocalPort '21115-21117' -Profile Any | Out-Null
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
Write-Host ' Ports à ouvrir sur la box : TCP 21115 à 21117 et UDP 21116 (pas d''autres)'
Write-Host " Dossier du serveur  : $Dossier"
Write-Host ' Sauvegardez id_ed25519 sur une clé USB rangée en lieu sûr : sans lui, il faudrait'
Write-Host ' reconfigurer tous les appareils. Ne l''envoyez jamais par message ou e-mail.'
Write-Host '============================================================' -ForegroundColor Green
