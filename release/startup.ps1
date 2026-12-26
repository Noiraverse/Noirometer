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

$names = "TaskRadarTestOn", "TaskRadarTestOff", "TaskRadarTestSix"
foreach ($name in $names) {
  Set-ItemProperty $run $name "cmd.exe /c echo started > `"$Out\$name.txt`""
}
"@echo started > `"$Out\TaskRadarTestFile.txt`"" | Set-Content "$folder\TaskRadarTestFile.cmd"
Set-State "Run" "TaskRadarTestSix" ([byte[]](6, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0))
Show-All "with entries of our own"

# The Task Manager of Windows, at its page for startup programs.
$ui = [System.Windows.Automation.AutomationElement]
$all = [System.Windows.Automation.Condition]::TrueCondition
function Get-Manager {
  foreach ($window in $ui::RootElement.FindAll("Children", $all)) {
    if ($window.Current.ClassName -eq "TaskManagerWindow") { return $window }
  }
}
function Show-Tree($window) {
  foreach ($one in $window.FindAll("Descendants", $all)) {
    $c = $one.Current
    if ($c.Name -or $c.AutomationId) { Write-Host "  $($c.ControlType.ProgrammaticName) '$($c.Name)' id=$($c.AutomationId) class=$($c.ClassName) on=$($c.IsEnabled) patterns=$(($one.GetSupportedPatterns() | ForEach-Object { $_.ProgrammaticName -replace 'PatternIdentifiers.Pattern', '' }) -join ',')" }
  }
}
Start-Process taskmgr.exe -ArgumentList "/0", "/startup"
Start-Sleep -Seconds 15
Save-Screen "manager"
$window = Get-Manager
if (-not $window) { Write-Host "no Task Manager window"; foreach ($w in $ui::RootElement.FindAll("Children", $all)) { Write-Host "  '$($w.Current.Name)' $($w.Current.ClassName)" } }
else { Show-Tree $window }
