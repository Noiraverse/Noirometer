# Finds out how Windows itself writes down that a startup program is on or off: it makes startup entries of its own, switches them
# in the Task Manager of Windows, and prints what changed. It starts Explorer again, so it is meant for the computers of GitHub.
param([string]$Out = "build")
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Windows.Forms, System.Drawing, UIAutomationClient, UIAutomationTypes

$run = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Run"
$approved = "Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved"
$folder = [Environment]::GetFolderPath("Startup")
$null = New-Item -ItemType Directory -Force $Out
$Out = (Resolve-Path $Out).Path

function Save-Screen([string]$name) {
  $all = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
  $picture = New-Object System.Drawing.Bitmap $all.Width, $all.Height
  [System.Drawing.Graphics]::FromImage($picture).CopyFromScreen($all.Location, [System.Drawing.Point]::Empty, $all.Size)
  $picture.Save("$Out\$name.png")
}

function Get-State([string]$list, [string]$name) {
  $key = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey("$approved\$list")
  if (-not $key) { return "no key" }
  $value = $key.GetValue($name)
  if ($null -eq $value) { return "no value" }
  return "$($key.GetValueKind($name)) " + (($value | ForEach-Object { $_.ToString("X2") }) -join " ")
}

function Set-State([string]$list, [string]$name, [byte[]]$bytes) {
  $key = [Microsoft.Win32.Registry]::CurrentUser.CreateSubKey("$approved\$list")
  $key.SetValue($name, $bytes, "Binary")
  $key.Close()
}

function Show-All([string]$when) {
  Write-Host "== $when"
  foreach ($root in "CurrentUser", "LocalMachine") {
    foreach ($list in "Run", "Run32", "StartupFolder") {
      $key = [Microsoft.Win32.Registry]::$root.OpenSubKey("$approved\$list")
      if (-not $key) { Write-Host "$root $list - no key"; continue }
      foreach ($name in $key.GetValueNames()) {
        Write-Host "$root $list '$name' $($key.GetValueKind($name)) $(($key.GetValue($name) | ForEach-Object { $_.ToString('X2') }) -join ' ')"
      }
    }
  }
}

$version = Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion"
Write-Host "$($version.ProductName) $($version.DisplayVersion) $($version.CurrentBuild).$($version.UBR), session $((Get-Process -Id $PID).SessionId), $env:USERNAME"
Show-All "before"

# One entry for each first byte that could be there, one without any, and a file in the startup folder.
$exe = "$Out\programs"
$null = New-Item -ItemType Directory -Force $exe
if (-not (Test-Path $run)) { $null = New-Item $run }
$names = @("RadarNone")
for ($i = 0; $i -lt 10; $i++) {
  $names += "Radar$i"
  Set-State "Run" "Radar$i" ([byte[]]($i, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0))
}
foreach ($name in $names) {
  Copy-Item "$env:SystemRoot\System32\cmd.exe" "$exe\$name.exe"
  Set-ItemProperty $run $name "`"$exe\$name.exe`" /c echo started > `"$Out\$name.txt`""
}
"@echo started > `"$Out\RadarFile.txt`"" | Set-Content "$folder\RadarFile.cmd"

$ui = [System.Windows.Automation.AutomationElement]
$scope = [System.Windows.Automation.TreeScope]
$all = [System.Windows.Automation.Condition]::TrueCondition
function Find-By($from, $property, [string]$value) {
  return $from.FindFirst($scope::Descendants, (New-Object System.Windows.Automation.PropertyCondition $property, $value))
}
function Press($button) { $button.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke() }
function Choose($item) { $item.GetCurrentPattern([System.Windows.Automation.SelectionItemPattern]::Pattern).Select() }

# The Task Manager of Windows, at its page for startup programs. Windows Server 2022 opens a small window first.
function Open-Manager {
  Start-Process taskmgr.exe -ArgumentList "/0", "/startup"
  for ($i = 0; $i -lt 20; $i++) {
    Start-Sleep -Seconds 1
    $script:window = $ui::RootElement.FindFirst($scope::Children, (New-Object System.Windows.Automation.PropertyCondition $ui::ClassNameProperty, "TaskManagerWindow"))
    if ($window -and (Find-By $window $ui::NameProperty "RadarNone")) { return }
    if ($window) {
      $more = Find-By $window $ui::NameProperty "More details"
      if ($more) { Press $more; Start-Sleep -Seconds 2 }
      $tab = Find-By $window $ui::NameProperty "Startup"
      if ($tab) { try { Choose $tab } catch { } }
    }
  }
  Write-Host "the Task Manager doesn't show the entries"
  foreach ($one in $window.FindAll($scope::Descendants, $all)) { if ($one.Current.Name) { Write-Host "  $($one.Current.ControlType.ProgrammaticName) '$($one.Current.Name)'" } }
}
function Close-Manager { Get-Process taskmgr -ErrorAction SilentlyContinue | Stop-Process -Force; Start-Sleep -Seconds 1 }
function Get-Shown([string]$name) {
  $item = Find-By $window $ui::NameProperty $name
  if (-not $item) { return "not in the list" }
  foreach ($one in $item.FindAll($scope::Descendants, $all)) { if ($one.Current.Name -in "Enabled", "Disabled") { return $one.Current.Name } }
  return "no status"
}
function Switch-There([string]$name, [string]$button) {
  $item = Find-By $window $ui::NameProperty $name
  if (-not $item) { Write-Host "$name isn't there"; return }
  Choose $item
  Start-Sleep -Milliseconds 700
  $press = Find-By $window $ui::NameProperty $button
  if (-not $press -or -not $press.Current.IsEnabled) { Write-Host "$name has no $button"; return }
  Press $press
  Start-Sleep -Milliseconds 1200
}

Open-Manager
Write-Host "== what the Task Manager says"
foreach ($name in $names + "RadarFile") { Write-Host "$name $(Get-Shown $name)" }
Write-Host "== what it writes"
foreach ($pair in ("Run", "RadarNone", "RadarNone"), ("Run", "Radar6", "Radar6"), ("Run", "Radar4", "Radar4"), ("Run", "Radar0", "Radar0"), ("StartupFolder", "RadarFile", "RadarFile.cmd")) {
  Switch-There $pair[1] "Disable"
  Write-Host "$($pair[1]) off: $(Get-State $pair[0] $pair[2]), it says $(Get-Shown $pair[1])"
  Switch-There $pair[1] "Enable"
  Write-Host "$($pair[1]) on: $(Get-State $pair[0] $pair[2]), it says $(Get-Shown $pair[1])"
}
Close-Manager

# Explorer starts these programs once for each time that somebody signs in. Without its note about that, it does so again.
$sessions = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\SessionInfo"
Get-ChildItem $sessions -Recurse -ErrorAction SilentlyContinue | ForEach-Object { Write-Host "note: $($_.Name)" }
Get-Process explorer -ErrorAction SilentlyContinue | Stop-Process -Force
Remove-Item $sessions -Recurse -Force -ErrorAction SilentlyContinue
Start-Sleep -Seconds 1
if (-not (Get-Process explorer -ErrorAction SilentlyContinue)) { Start-Process explorer.exe }
for ($i = 0; $i -lt 40 -and -not (Test-Path "$Out\Radar2.txt"); $i++) { Start-Sleep -Seconds 1 }
Start-Sleep -Seconds 12
Write-Host "== what Windows started"
foreach ($name in $names + "RadarFile") { Write-Host "$name $(Test-Path "$Out\$name.txt")" }

foreach ($name in $names) { Remove-ItemProperty $run $name }
Remove-Item "$folder\RadarFile.cmd"
