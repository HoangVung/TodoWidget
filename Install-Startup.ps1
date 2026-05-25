$WshShell = New-Object -ComObject WScript.Shell
$StartupFolder = $WshShell.SpecialFolders.Item("Startup")
$ShortcutPath = Join-Path $StartupFolder "ReminderWidget.lnk"
$Shortcut = $WshShell.CreateShortcut($ShortcutPath)

$ScriptPath = Join-Path $PSScriptRoot "Start-Widget.vbs"
$Shortcut.TargetPath = "wscript.exe"
$Shortcut.Arguments = "`"$ScriptPath`""
$Shortcut.WorkingDirectory = $PSScriptRoot
$Shortcut.Description = "Reminder Widget Startup"
$Shortcut.Save()

Write-Output "Startup shortcut created successfully at: $ShortcutPath"
