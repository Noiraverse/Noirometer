# Compares Task Radar with Windows. It makes startup entries of its own, switches them in the Task Manager of Windows and in Task
# Radar, looks whether both write and show the same, and then lets Windows start what is on. For that it starts Explorer again, so
# it is meant for the computers of GitHub: release/startup.ps1 -App TaskRadar.exe -Starter started.exe -Out FOLDER
param([string]$App = "build/TaskRadar.exe", [string]$Starter = "build/started.exe", [string]$Out = "build/startup")
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Windows.Forms, System.Drawing, UIAutomationClient, UIAutomationTypes

$run = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Run"
$approved = "Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved"
$folder = [Environment]::GetFolderPath("Startup")
$null = New-Item -ItemType Directory -Force $Out
$Out = (Resolve-Path $Out).Path
$App = (Resolve-Path $App).Path
# Otherwise a mistake waits for somebody to click it away.
$env:NOICE_QUIET = "1"
$script:wrong = 0

# Goes on after a mistake, because what comes later can explain it.
function Check([string]$what, $good) {
  if ($good) { Write-Host "ok: $what" } else { Write-Host "FAILED: $what"; $script:wrong++ }
}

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

# One entry for each first byte that could be there, one without any, and two files in the startup folder.
$exe = "$Out\programs"
$null = New-Item -ItemType Directory -Force $exe
if (-not (Test-Path $run)) { $null = New-Item $run }
$names = @("RadarNone")
for ($i = 0; $i -lt 10; $i++) {
  $names += "Radar$i"
  Set-State "Run" "Radar$i" ([byte[]]($i, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0))
}
$commands = @{}
foreach ($name in $names) {
  # Without a description in it, so that the Task Manager can only call it by the name of its file.
  Copy-Item $Starter "$exe\$name.exe"
  $commands[$name] = "`"$exe\$name.exe`" `"$Out\$name.txt`""
  Set-ItemProperty $run $name $commands[$name]
}
$files = "RadarFileA", "RadarFileB"
foreach ($name in $files) { "@echo started > `"$Out\$name.txt`"" | Set-Content "$folder\$name.cmd" }

$ui = [System.Windows.Automation.AutomationElement]
$scope = [System.Windows.Automation.TreeScope]
$all = [System.Windows.Automation.Condition]::TrueCondition
function Find-By($from, $property, [string]$value) {
  return $from.FindFirst($scope::Descendants, (New-Object System.Windows.Automation.PropertyCondition $property, $value))
}
function Press($button) { $button.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke() }
function Choose($item) { $item.GetCurrentPattern([System.Windows.Automation.SelectionItemPattern]::Pattern).Select() }

# The Task Manager of Windows, at its page for startup programs. The one of Windows Server 2022 has no such page.
function Open-Manager {
  Start-Process taskmgr.exe -ArgumentList "/0", "/startup"
  for ($i = 0; $i -lt 20; $i++) {
    Start-Sleep -Seconds 1
    $script:window = $ui::RootElement.FindFirst($scope::Children, (New-Object System.Windows.Automation.PropertyCondition $ui::ClassNameProperty, "TaskManagerWindow"))
    if ($window -and (Find-By $window $ui::NameProperty "RadarNone")) {
      # The list only has the rows that can be seen, and fills up for a moment.
      try { $window.GetCurrentPattern([System.Windows.Automation.WindowPattern]::Pattern).SetWindowVisualState("Maximized") } catch { Write-Host "the Task Manager stays small: $_" }
      Start-Sleep -Seconds 3
      return $true
    }
  }
  return $false
}
function Close-Manager { Get-Process taskmgr -ErrorAction SilentlyContinue | Stop-Process -Force; Start-Sleep -Seconds 1 }
function Get-Shown([string]$name) {
  # The rows are made again now and then, and one can be missing for a moment.
  for ($i = 0; $i -lt 20; $i++) {
    $item = Find-By $window $ui::NameProperty $name
    if ($item) { break }
    Start-Sleep -Milliseconds 500
  }
  if (-not $item) {
    Write-Host "the list: $(($window.FindAll($scope::Descendants, $all) | Where-Object { $_.Current.ClassName -like "Tm*Item*" } | ForEach-Object { "'$($_.Current.Name)'" }) -join ", ")"
    Save-Screen "missing"
    return "not in the list"
  }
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

# What Task Radar does with these steps, as a person would do them. The window isn't seen.
function Use-Radar([string]$name, [string[]]$steps) {
  @("size 900 1000", "wait 300", "click Startup", "wait 300") + $steps + "wait 300", "save $Out\$name.png", "show" | Set-Content "$Out\$name.steps"
  $env:NOICE_SCRIPT = "$Out\$name.steps"
  $process = Start-Process $App -PassThru -RedirectStandardOutput "$Out\$name.said"
  $null = $process.Handle
  $good = $process.WaitForExit(60000)
  $env:NOICE_SCRIPT = ""
  Check "Task Radar did its steps ($name)" ($good -and $process.ExitCode -eq 0)
  Get-Content "$Out\$name.said" | Select-String "Radar|Undo|are on|switch" | ForEach-Object { Write-Host "  $_" }
}
# The log has the picture as text, because that is easier to get at than a file.
function Show-Picture([string]$name) {
  $picture = [System.Drawing.Image]::FromFile("$Out\$name.png")
  $memory = New-Object System.IO.MemoryStream
  $picture.Save($memory, [System.Drawing.Imaging.ImageFormat]::Png)
  $picture.Dispose()
  Write-Host "PICTURE $name"
  $all = [Convert]::ToBase64String($memory.ToArray())
  for ($i = 0; $i -lt $all.Length; $i += 2000) { Write-Host "|$($all.Substring($i, [Math]::Min(2000, $all.Length - $i)))" }
}
function Test-State([string]$list, [string]$name, [int]$first) {
  $state = Get-State $list $name
  $zeros = $state.EndsWith("00 00 00 00 00 00 00 00")
  Check "$name has ${first}: $state" ($state.StartsWith("Binary 0$first 00 00 00 ") -and $zeros -eq ($first % 2 -eq 0))
}

# Where Windows keeps the state of startup programs from the Microsoft Store.
$store = "HKCU:\Software\Classes\Local Settings\Software\Microsoft\Windows\CurrentVersion\AppModel"
function Show-Store([string]$when) {
  Write-Host "== store apps $when"
  Get-ChildItem "$store\SystemAppData" -ErrorAction SilentlyContinue | ForEach-Object {
    $family = $_.PSChildName
    foreach ($task in Get-ChildItem $_.PSPath -ErrorAction SilentlyContinue) {
      if ($null -ne $task.GetValue("State")) { Write-Host "store: $family $($task.PSChildName): $(($task.GetValueNames() | ForEach-Object { "$_=$($task.GetValue($_)) ($($task.GetValueKind($_)))" }) -join ', ')" }
    }
  }
}
Show-Store "before"
foreach ($one in Get-ChildItem "$store\Repository\Packages" -ErrorAction SilentlyContinue | Select-Object -First 400) {
  if ($one.PSChildName -match "Terminal|Copilot") { Write-Host "package: $($one.PSChildName) $(($one.GetValueNames() | ForEach-Object { "$_=$($one.GetValue($_))" }) -join ', ')" }
}
Get-AppxPackage | Where-Object { $_.Name -match "Terminal|Copilot" } | ForEach-Object { $m = [xml](Get-Content "$($_.InstallLocation)\AppxManifest.xml"); Write-Host "manifest: $($_.PackageFullName)"; $m.GetElementsByTagName("desktop:Extension") + $m.GetElementsByTagName("uap5:Extension") | ForEach-Object { Write-Host "  $($_.OuterXml)" } }

$manager = Open-Manager
Check "only Windows Server 2022 has no page for startup programs" ($manager -or $version.CurrentBuild -eq "20348")
if ($manager) {
  foreach ($name in $names) {
    $shown = "Enabled"
    if ($name -match "[13579]$") { $shown = "Disabled" }
    Check "the Task Manager shows $name as $shown" ((Get-Shown $name) -eq $shown)
  }
  # What it writes: the number before, and the one after switching off and on.
  foreach ($one in ("Run", "RadarNone", "RadarNone", 3, 2), ("Run", "Radar0", "Radar0", 3, 2), ("Run", "Radar6", "Radar6", 7, 6), ("Run", "Radar4", "Radar4", 7, 6), ("StartupFolder", "RadarFileA", "RadarFileA.cmd", 3, 2)) {
    Switch-There $one[1] "Disable"
    Test-State $one[0] $one[2] $one[3]
    Switch-There $one[1] "Enable"
    Test-State $one[0] $one[2] $one[4]
  }
  Close-Manager
}

$eight = Get-State "Run" "Radar8"
if ($manager) {
  $null = Open-Manager
  foreach ($name in "Terminal", "Copilot") {
    Write-Host "store: $name is $(Get-Shown $name)"
    Switch-There $name "Enable"
    Show-Store "after switching on $name"
    Switch-There $name "Disable"
    Show-Store "after switching it off"
  }
  Close-Manager
}

# The same in Task Radar: with the button, with Enter, and back with Undo.
Use-Radar "first" 'click "RadarNone"', 'click button "Switch off"', "wait 200", 'click "Radar6"', "key Enter", "wait 200", 'click "Radar3"', 'click button "Switch on"', "wait 200", 'click "Radar7"', "key Enter", "wait 200", 'click "RadarFileB.cmd"', 'click button "Switch off"', "wait 200", 'click "Radar2"', 'click button "Switch off"', "wait 200", 'click "Undo #1"', "wait 200", 'click "Radar8"', "key Enter"
Show-Picture "first"
Test-State "Run" "RadarNone" 3
Test-State "Run" "Radar6" 7
Test-State "Run" "Radar3" 2
Test-State "Run" "Radar7" 6
Test-State "Run" "Radar2" 2
Test-State "StartupFolder" "RadarFileB.cmd" 3
Check "it left alone what it doesn't know" ((Get-State "Run" "Radar8") -eq $eight)
Write-Host "Radar8: $eight, now $(Get-State "Run" "Radar8")"
$history = "$env:APPDATA\Task Radar\startup history.txt"
Get-Content $history | Write-Host
Check "the history has 7 changes" (@(Get-Content $history).Count -eq 7)

if ($manager) {
  $null = Open-Manager
  foreach ($one in ("RadarNone", "Disabled"), ("Radar6", "Disabled"), ("Radar3", "Enabled"), ("Radar7", "Enabled"), ("Radar2", "Enabled"), ("RadarFileB", "Disabled")) {
    $shown = Get-Shown $one[0]
    Check "the Task Manager shows $($one[0]) as $($one[1]) after Task Radar switched it ($shown)" ($shown -eq $one[1])
  }
  Close-Manager
}

# Explorer starts these programs once for each time that somebody signs in. Without its note about that, it does so again.
# Windows may not have finished its own start of this session before, when all of them were still on. What started then doesn't count.
$early = Get-ChildItem "$Out\Radar*.txt"
foreach ($one in $early) { Write-Host "started before: $($one.BaseName) at $($one.LastWriteTime.ToString('HH:mm:ss'))" }
Write-Host "Explorer starts again at $(Get-Date -Format 'HH:mm:ss')"
$early | Remove-Item
$sessions = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\SessionInfo"
Get-Process explorer -ErrorAction SilentlyContinue | Stop-Process -Force
Remove-Item $sessions -Recurse -Force -ErrorAction SilentlyContinue
Start-Sleep -Seconds 1
if (-not (Get-Process explorer -ErrorAction SilentlyContinue)) { Start-Process explorer.exe }
for ($i = 0; $i -lt 40 -and -not (Test-Path "$Out\RadarFileA.txt"); $i++) { Start-Sleep -Seconds 1 }
Write-Host "waited $i seconds"
Start-Sleep -Seconds 5
# Explorer of Windows 11 doesn't start anything this way, and that of Windows Server 2025 leaves out the startup folder. What is on
# shows whether Explorer came that far, and only then it means something that the others didn't start.
$runs = Test-Path "$Out\Radar0.txt"
$opens = Test-Path "$Out\RadarFileA.txt"
Check "Windows Server starts programs here ($runs, files $opens)" (($runs -or $version.CurrentBuild -notin "20348", "26100") -and ($opens -or $version.CurrentBuild -ne "20348"))
foreach ($name in $names + $files) {
  $on = $name -notin "RadarNone", "Radar1", "Radar5", "Radar6", "Radar9", "RadarFileB"
  $started = Test-Path "$Out\$name.txt"
  $far = $runs
  if ($name -in $files) { $far = $opens }
  if (-not $far) { Write-Host "can't say: $name"; if (-not $on) { Check "$name didn't start" (-not $started) }; continue }
  $what = "didn't start"
  if ($on) { $what = "started" }
  Check "Windows $what $name" ($started -eq $on)
}

foreach ($name in $names) { Check "the entry $name is as it was" ((Get-ItemProperty $run).$name -eq $commands[$name]) }
foreach ($name in $files) { Check "the file $name is still there" (Test-Path "$folder\$name.cmd") }

# The made-up PC: a click on a switch, a click on Undo, a program for everyone, and a picture with some changes.
# Dark, like the other pictures in the README.
Set-ItemProperty "HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize" AppsUseLightTheme 0 -Type DWord
$env:NOICE_SCRIPT = "$Out\demo.steps"
"wait 300", "click Startup", "wait 200", "click 232,203", "wait 100", "expect Chat starts with Windows again.", "click 783,503", "wait 100", "expect Chat no longer starts with Windows.",
  "click 232,181", "wait 100", "expect Backup starts for everyone on this PC.", "missing Backup no longer", "save $Out\everyone.png",
  "click 60,203", 'click button "Switch on"', "wait 100", "click 60,225", 'click button "Switch off"', "wait 200", "save $Out\demo.png" | Set-Content $env:NOICE_SCRIPT
$process = Start-Process $App -ArgumentList "--demo" -PassThru -Wait -RedirectStandardOutput "$Out\demo.said"
Check "the switches and Undo take clicks" ($process.ExitCode -eq 0)
if ($process.ExitCode -ne 0) { Get-Content "$Out\demo.said" | Write-Host }
Show-Picture "demo"
# The page About: the version check in the made-up PC finds one, and the real one asks GitHub.
"wait 300", "click About", "wait 200", "expect Look for a new version once a day", 'click button "Look for a new version"', "wait 200", "expect Task Radar 9.9.9 is out", "save $Out\about.png", 'click button "Later"', "wait 200", "missing 9.9.9" | Set-Content $env:NOICE_SCRIPT
$process = Start-Process $App -ArgumentList "--demo" -PassThru -Wait -RedirectStandardOutput "$Out\about.said"
Check "the page About says when there is a new version" ($process.ExitCode -eq 0)
if ($process.ExitCode -ne 0) { Get-Content "$Out\about.said" | Write-Host }
Show-Picture "about"
"wait 300", "click About", "wait 200", 'click button "Look for a new version"', "wait 8000", "show" | Set-Content $env:NOICE_SCRIPT
Start-Process $App -Wait -RedirectStandardOutput "$Out\news.said"
$said = "$(Get-Content "$Out\news.said" | Select-String "newest version|Can't look|is out")"
Write-Host $said
# GitHub answers only so many questions from one address in an hour, and its own computers share theirs.
Check "it asks GitHub" ($said -match "You have the newest version|is out|with (403|429)")
Show-Picture "everyone"

foreach ($name in $names) { Remove-ItemProperty $run $name }
foreach ($name in $files) { Remove-Item "$folder\$name.cmd" }
if ($wrong -gt 0) { throw "$wrong things went wrong" }
