Set shell = CreateObject("WScript.Shell")
Set fso = CreateObject("Scripting.FileSystemObject")

scriptDir = fso.GetParentFolderName(WScript.ScriptFullName)
launcherPath = fso.BuildPath(scriptDir, "Start-Widget.ps1")

command = "powershell.exe -NoProfile -ExecutionPolicy Bypass -File """ & launcherPath & """"
shell.Run command, 0, False
