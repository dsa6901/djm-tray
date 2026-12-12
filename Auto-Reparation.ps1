$rapport = @("Auto-reparation v3")

# 1) Impression : travaux bloques depuis plus de 15 minutes
try {
    $spool = Join-Path $env:SystemRoot "System32\spool\PRINTERS"
    $vieux = @(Get-ChildItem $spool -File -ErrorAction SilentlyContinue | Where-Object { $_.LastWriteTime -lt (Get-Date).AddMinutes(-15) })
    if ($vieux.Count -gt 0) {
        Stop-Service Spooler -Force -ErrorAction Stop
        (Get-Service Spooler).WaitForStatus("Stopped", "00:00:30")
        Get-ChildItem $spool -File -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue
        Start-Service Spooler -ErrorAction Stop
        $rapport += "CORRIGE : spooler nettoye ($($vieux.Count) fichier(s) bloque(s))"
    } else { $rapport += "OK : impression" }
} catch {
    Start-Service Spooler -ErrorAction SilentlyContinue
    $rapport += "ERREUR spooler : $($_.Exception.Message)"
}

# 2) DJM Tray : relance si arrete (utilisateur connecte)
$exe = Join-Path $env:ProgramData "DJM\DJMTray.exe"
if (-not (Test-Path $exe)) { $rapport += "INFO : DJM Tray non installe" }
elseif (-not (Get-CimInstance Win32_ComputerSystem).UserName) { $rapport += "INFO : aucun utilisateur connecte" }
elseif (Get-Process DJMTray -ErrorAction SilentlyContinue) { $rapport += "OK : DJM Tray" }
else {
    Start-ScheduledTask -TaskName "DJMTray" -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 3
    if (Get-Process DJMTray -ErrorAction SilentlyContinue) { $rapport += "CORRIGE : DJM Tray relance" }
    else { $rapport += "ERREUR : DJM Tray non relance" }
}

# 3) Disque C: moins de 10 % libre -> nettoyage des temporaires de plus de 7 jours
$c = Get-PSDrive C
$libre = [math]::Round($c.Free / ($c.Used + $c.Free) * 100)
if ($libre -lt 10) {
    $dossiers = @("$env:SystemRoot\Temp") + @(Get-ChildItem "C:\Users" -Directory -ErrorAction SilentlyContinue | ForEach-Object { Join-Path $_.FullName "AppData\Local\Temp" })
    foreach ($d in $dossiers) {
        if (Test-Path $d) {
            Get-ChildItem $d -Recurse -Force -File -ErrorAction SilentlyContinue |
                Where-Object { $_.LastWriteTime -lt (Get-Date).AddDays(-7) } |
                Remove-Item -Force -ErrorAction SilentlyContinue
        }
    }
    $c2 = Get-PSDrive C
    $libre2 = [math]::Round($c2.Free / ($c2.Used + $c2.Free) * 100)
    $rapport += "CORRIGE : disque C: $libre % -> $libre2 % libre"
} else { $rapport += "OK : disque C: $libre % libre" }

# 4) Redemarrage : simple alerte, sans redemarrer
$jours = [int]((Get-Date) - (Get-CimInstance Win32_OperatingSystem).LastBootUpTime).TotalDays
if ($jours -gt 14) { $rapport += "ATTENTION : PC allume depuis $jours jours (redemarrage conseille)" }
else { $rapport += "OK : demarre il y a $jours jour(s)" }

# 5) Sante des disques (detection uniquement)
try {
    foreach ($p in (Get-PhysicalDisk -ErrorAction Stop)) {
        if ($p.HealthStatus -ne "Healthy") {
            $rapport += "ALERTE DISQUE : $($p.FriendlyName) etat $($p.HealthStatus) / $($p.OperationalStatus)"
        } else {
            $rapport += "OK : disque $($p.FriendlyName) ($($p.MediaType)) sain"
        }
    }
} catch { $rapport += "INFO : sante des disques non lisible" }

try {
    foreach ($s in (Get-CimInstance -Namespace root\wmi -ClassName MSStorageDriver_FailurePredictStatus -ErrorAction Stop)) {
        if ($s.PredictFailure) { $rapport += "ALERTE SMART : defaillance de disque predite ($($s.InstanceName))" }
    }
} catch { }

$err = @(Get-WinEvent -FilterHashtable @{ LogName = "System"; ProviderName = "disk", "Ntfs"; Level = 1, 2; StartTime = (Get-Date).AddDays(-7) } -ErrorAction SilentlyContinue)
if ($err.Count -gt 0) { $rapport += "ATTENTION : $($err.Count) erreur(s) disque/NTFS en 7 jours (derniere : $($err[0].TimeCreated))" }
else { $rapport += "OK : aucune erreur disque recente" }

# 6) Verification et reparation du systeme de fichiers (C:)
if ($rapport -match "ALERTE") {
    $rapport += "INFO : reparation NON lancee car un disque est signale defaillant, sauvegarder les donnees d'abord"
} else {
    try {
        $scan = Repair-Volume -DriveLetter C -Scan -ErrorAction Stop
        if ("$scan" -eq "NoErrorsFound") {
            $rapport += "OK : systeme de fichiers C: sans erreur"
        } else {
            $fix = Repair-Volume -DriveLetter C -SpotFix -ErrorAction Stop
            $rapport += "CORRIGE : erreurs detectees sur C: (scan : $scan), reparation lancee (resultat : $fix) - un redemarrage peut etre necessaire pour la terminer"
        }
    } catch {
        $msg = "$($_.Exception.Message)"
        if ($msg -match "already running|deja|en cours") {
            $rapport += "INFO : un scan de C: est deja en cours, verification reportee au prochain passage"
        } else {
            $rapport += "ERREUR reparation C: : $msg"
        }
    }
}

"[$env:COMPUTERNAME]"
$rapport
