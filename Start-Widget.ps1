$ScriptPath = Join-Path $PSScriptRoot "ReminderWidget.ps1"

if (-not (Test-Path $ScriptPath)) {
    Write-Error "ReminderWidget.ps1 was not found."
    exit 1
}

$existing = Get-CimInstance Win32_Process -Filter "Name = 'powershell.exe' OR Name = 'powershell_ise.exe'" |
    Where-Object {
        $_.CommandLine -and
        $_.CommandLine -match [regex]::Escape("ReminderWidget.ps1") -and
        $_.CommandLine -match [regex]::Escape($ScriptPath)
    }

if ($existing) {
    Write-Output "Reminder Widget is already running."
    exit 0
}

Start-Process -FilePath "powershell.exe" `
    -ArgumentList @("-NoProfile", "-ExecutionPolicy", "Bypass", "-File", "`"$ScriptPath`"") `
    -WorkingDirectory $PSScriptRoot `
    -WindowStyle Hidden

Write-Output "Reminder Widget started in the background."
