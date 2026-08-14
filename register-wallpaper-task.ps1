<#
============================================================
 Registers a Windows Task Scheduler job that runs
 shuffle-wallpapers.ps1 every 15 minutes, indefinitely.

 Windows equivalent of installing wallpaper-shuffler.cron.

 Usage (from an ordinary PowerShell prompt — no admin needed
 for a per-user task):
   .\register-wallpaper-task.ps1

 To remove it later:
   Unregister-ScheduledTask -TaskName "WallpaperShuffler" -Confirm:$false
============================================================
#>

$TaskName    = 'WallpaperShuffler'
$ScriptPath  = Join-Path $PSScriptRoot 'shuffle-wallpapers.ps1'
$LogPath     = Join-Path $PSScriptRoot 'shuffle-wallpapers.log'

if (-not (Test-Path $ScriptPath)) {
    Write-Error "Could not find shuffle-wallpapers.ps1 next to this script at:`n  $ScriptPath"
    exit 1
}

# Wrap in cmd.exe so stdout/stderr can be redirected to a log file,
# same as the '>> shuffle-wallpapers.log 2>&1' in the cron entry.
$psCommand = "powershell.exe -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$ScriptPath`" >> `"$LogPath`" 2>&1"
$action    = New-ScheduledTaskAction -Execute 'cmd.exe' -Argument "/c $psCommand"

$trigger = New-ScheduledTaskTrigger -Once -At (Get-Date) `
    -RepetitionInterval (New-TimeSpan -Minutes 15) `
    -RepetitionDuration ([TimeSpan]::MaxValue)

$settings = New-ScheduledTaskSettingsSet `
    -AllowStartIfOnBatteries `
    -DontStopIfGoingOnBatteries `
    -StartWhenAvailable `
    -MultipleInstances IgnoreNew

Register-ScheduledTask -TaskName $TaskName `
    -Action $action `
    -Trigger $trigger `
    -Settings $settings `
    -Description 'Shuffles the dual-monitor wallpaper every 15 minutes.' `
    -Force | Out-Null

Write-Output "Task '$TaskName' registered — runs every 15 minutes."
Write-Output "Log file: $LogPath"
Write-Output ""
Write-Output "To run it once immediately:  Start-ScheduledTask -TaskName '$TaskName'"
Write-Output "To remove it:                Unregister-ScheduledTask -TaskName '$TaskName' -Confirm:`$false"
