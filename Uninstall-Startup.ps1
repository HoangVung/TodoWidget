$WshShell = New-Object -ComObject WScript.Shell
$StartupFolder = $WshShell.SpecialFolders.Item("Startup")
$ShortcutPath = Join-Path $StartupFolder "ReminderWidget.lnk"

if (Test-Path $ShortcutPath) {
    Remove-Item $ShortcutPath -Force
    Write-Output "Startup shortcut removed successfully."
} else {
    Write-Output "Startup shortcut does not exist."
}
