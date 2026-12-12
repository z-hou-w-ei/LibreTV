' LibreTV Tray - start tray-LibreTV.ps1 with no console window
Dim sh, baseDir, cmd
Set sh = CreateObject("WScript.Shell")
baseDir = Left(WScript.ScriptFullName, InStrRev(WScript.ScriptFullName, "\"))
cmd = "powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File """ & baseDir & "tray-LibreTV.ps1"""
sh.Run cmd, 0, False