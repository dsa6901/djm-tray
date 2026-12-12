# Desinstallation de DJM Tray (a lancer via MeshCentral / ScriptTask, PowerShell)
$dir = Join-Path $env:ProgramData "DJM"

# Supprime la tache de demarrage si elle existe (sans erreur si absente)
schtasks /query /tn "DJMTray" 2>&1 | Out-Null
if ($LASTEXITCODE -eq 0) { schtasks /delete /tn "DJMTray" /f 2>&1 | Out-Null }

Get-Process DJMTray -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
Start-Sleep -Seconds 1
if (Test-Path $dir) { Remove-Item -Recurse -Force $dir -ErrorAction SilentlyContinue }

schtasks /query /tn "DJMTray" 2>&1 | Out-Null
$taskLeft = ($LASTEXITCODE -eq 0)
if ((Test-Path $dir) -or $taskLeft) {
    "ERREUR : desinstallation incomplete"
} else {
    "OK : DJM Tray desinstalle"
}
