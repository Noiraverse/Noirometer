# Installs Task Radar as a person would, uses it, installs it again over the open window, and takes it away.
# It changes the PC it runs on, so it is meant for the computers of GitHub: release/test.ps1 -From FOLDER -Out FOLDER
param([string]$From = "build", [string]$Out = "build")
$ErrorActionPreference = "Stop"
# Otherwise a mistake waits for somebody to click it away.
$env:NOICE_QUIET = "1"

$version = (Get-Content "$PSScriptRoot/../version.txt").Trim()
$setup = (Resolve-Path "$From/TaskRadar-Setup.exe").Path
$single = (Resolve-Path "$From/TaskRadar.exe").Path
$folder = "$env:LOCALAPPDATA\Programs\Task Radar"
$app = "$folder\TaskRadar.exe"
$shortcut = "$env:APPDATA\Microsoft\Windows\Start Menu\Programs\Task Radar.lnk"
$settings = "$env:APPDATA\Task Radar\settings.txt"
$entry = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\{8F0B1D52-6C0E-4B7B-9C39-5A1D2E7F4C16}_is1"
$silent = "/VERYSILENT", "/SUPPRESSMSGBOXES", "/NORESTART"

function Check([string]$what, $good) {
  if (-not $good) { throw "FAILED: $what" }
  Write-Host "ok: $what"
}

function Run([string]$file, [string[]]$words) {
  $process = Start-Process $file -ArgumentList $words -PassThru
  if (-not $process.WaitForExit(120000)) { throw "FAILED: $file didn't end" }
  return $process.ExitCode
}

function Open-App {
  $process = Start-Process $app -PassThru
  # Keeps its exit code readable after it has ended.
  $null = $process.Handle
  for ($i = 0; $i -lt 100; $i++) {
    $process.Refresh()
    if ($process.HasExited) { throw "FAILED: Task Radar ended with $($process.ExitCode)" }
    if ($process.MainWindowHandle -ne 0) { break }
    Start-Sleep -Milliseconds 100
  }
  Check "the window is called $($process.MainWindowTitle)" ($process.MainWindowTitle -eq "Task Radar")
  return $process
}

function Save-Screen([string]$name) {
  Add-Type -AssemblyName System.Windows.Forms, System.Drawing
  $all = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
  $picture = New-Object System.Drawing.Bitmap $all.Width, $all.Height
  [System.Drawing.Graphics]::FromImage($picture).CopyFromScreen($all.Location, [System.Drawing.Point]::Empty, $all.Size)
  $picture.Save("$((Resolve-Path $Out).Path)\$name.png")
}

$about = (Get-Item $single).VersionInfo
Check "the single exe says it is $($about.ProductName) $($about.ProductVersion)" ($about.ProductName -eq "Task Radar" -and $about.ProductVersion -eq $version)

# The single exe works from any folder. This also prints how much it needs.
$said = "$Out/measure.txt"
$process = Start-Process $single -ArgumentList "--measure" -PassThru -RedirectStandardOutput $said
$null = $process.Handle
Check "the single exe closes after measuring" $process.WaitForExit(90000)
Get-Content $said | Write-Host
Check "the single exe measured itself" ($process.ExitCode -eq 0 -and (Get-Item $said).Length -gt 0)

Check "the installer ends well" ((Run $setup $silent) -eq 0)
Check "the program is there" (Test-Path $app)
Check "the licenses are there" ((Test-Path "$folder\LICENSE.txt") -and (Test-Path "$folder\NOTICES.txt"))
Check "it is in the Start menu" (Test-Path $shortcut)
Check "Windows lists version $version" ((Get-ItemProperty $entry).DisplayVersion -eq $version)

$process = Open-App
Start-Sleep -Seconds 5
Save-Screen "window"
$process.Refresh()
Check "it is still open after 5 seconds" (-not $process.HasExited)

$remover = "$folder\unins000.exe"
$null = Run $remover $silent
Check "it can't be uninstalled while it is open" ((Test-Path $app) -and -not $process.HasExited)

$log = "$((Resolve-Path $Out).Path)\update.txt"
$code = Run $setup ($silent + "/LOG=`"$log`"")
if ($code -ne 0) { Get-Content $log | Write-Host }
Check "a new version installs over the open one ($code)" ($code -eq 0)
Check "and closes it first" $process.WaitForExit(5000)

$process = Open-App
Start-Sleep -Seconds 2
$null = $process.CloseMainWindow()
Check "it closes" $process.WaitForExit(10000)
Check "it closes well" ($process.ExitCode -eq 0)
Check "it kept its settings" (Test-Path $settings)
# As if somebody had switched a startup program.
$history = "$env:APPDATA\Task Radar\startup history.txt"
"" | Set-Content $history

$null = Run $remover $silent
# The uninstaller deletes itself a moment after it has ended.
for ($i = 0; $i -lt 50 -and (Test-Path $folder); $i++) { Start-Sleep -Milliseconds 200 }
Check "its folder is gone" (-not (Test-Path $folder))
Check "the Start menu forgot it" (-not (Test-Path $shortcut))
Check "Windows forgot it" (-not (Test-Path $entry))
Check "its settings and its history are gone" (-not (Test-Path (Split-Path $settings)))
