# Desinstallation de DJM Tray (a lancer via MeshCentral : "Executer des commandes", PowerShell)
try {
    $ErrorActionPreference = "SilentlyContinue"
    Unregister-ScheduledTask -TaskName "DJMTray" -Confirm:$false
    Get-Process DJMTray | Stop-Process -Force
    Start-Sleep -Seconds 1
    $dir = Join-Path $env:ProgramData "DJM"
    Remove-Item -Recurse -Force $dir
    if ((Test-Path $dir) -or (Get-ScheduledTask -TaskName "DJMTray" -ErrorAction SilentlyContinue)) {
        "ERREUR : desinstallation incomplete"
        exit 1
    }
    "OK : DJM Tray desinstalle"
} catch {
    "ERREUR : $($_.Exception.Message)"
    exit 1
}
