# Measures task managers side by side. README.md says how to use it.
#   race.ps1 -Quick        a short trial, about 3 minutes
#   race.ps1               the race, about 17 minutes
#   race.ps1 -Long         more rounds and longer looks, about 45 minutes
#   race.ps1 -Locked       for a PC with a locked screen, without administrator rights, about 17 minutes. No pictures and
#                          no Windows Task Manager. Programs may draw less then, so these numbers are only a first look
param([switch]$Quick, [switch]$Long, [switch]$Locked, [string]$Only = "", [string]$Out = "")
$ErrorActionPreference = "Stop"
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
if (-not $Out) { $Out = Join-Path $here ("results-" + (Get-Date -Format "yyyyMMdd-HHmm")) }
$opens = 8; $rest = 20; $watch = 60; $crowdWatch = 20; $crowds = @(500, 2000)
if ($Long) { $opens = 20; $rest = 60; $watch = 300; $crowdWatch = 60 }
if ($Quick) { $opens = 3; $rest = 5; $watch = 10; $crowdWatch = 10; $crowds = @(500) }
$works = 1
if ($Locked) { $crowds = @(500); $works = 2 }

# Only C# 5 here, because that's what the PowerShell of Windows understands.
Add-Type -TypeDefinition @'
using System; using System.Collections.Generic; using System.Diagnostics; using System.IO; using System.Runtime.InteropServices; using System.Text;
public class One { public int Id; public string Name; public long Memory; public long Time; }
public class Look { public double Ms; public int Edges; public bool InFront; }
public static class Race {
  [DllImport("ntdll.dll")] static extern int NtQuerySystemInformation(int c, IntPtr p, int n, out int need);
  delegate bool Each(IntPtr w, IntPtr x);
  [DllImport("user32.dll")] static extern bool EnumWindows(Each e, IntPtr x);
  [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr w);
  [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr w, out int id);
  [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr w, out R r);
  [DllImport("user32.dll")] static extern bool SetWindowPos(IntPtr w, IntPtr after, int x, int y, int cx, int cy, uint f);
  [DllImport("user32.dll")] static extern bool PostMessage(IntPtr w, uint m, IntPtr a, IntPtr b);
  [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
  [DllImport("user32.dll")] static extern IntPtr GetDC(IntPtr w);
  [DllImport("user32.dll")] static extern int ReleaseDC(IntPtr w, IntPtr d);
  [DllImport("gdi32.dll")] static extern IntPtr CreateCompatibleDC(IntPtr d);
  [DllImport("gdi32.dll")] static extern IntPtr CreateDIBSection(IntPtr d, ref H h, uint u, out IntPtr bits, IntPtr s, uint o);
  [DllImport("gdi32.dll")] static extern IntPtr SelectObject(IntPtr d, IntPtr o);
  [DllImport("gdi32.dll")] static extern bool DeleteObject(IntPtr o);
  [DllImport("gdi32.dll")] static extern bool DeleteDC(IntPtr d);
  [DllImport("gdi32.dll")] static extern bool BitBlt(IntPtr d, int x, int y, int w, int h, IntPtr s, int sx, int sy, uint r);
  [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] static extern bool SetForegroundWindow(IntPtr w);
  [DllImport("user32.dll")] static extern void keybd_event(byte key, byte scan, uint flags, IntPtr x);
  struct R { public int L, T, Rr, B; }
  struct H { public int size, w, h; public short planes, bits; public int comp, image, xp, yp, used, imp; }

  [DllImport("kernel32.dll")] static extern IntPtr GetCurrentThread();
  [DllImport("kernel32.dll")] static extern bool QueryThreadCycleTime(IntPtr t, out ulong cycles);
  // How many cycles a second has, from a thread that works for 0.2 seconds. The median of 5, in case something interrupts one.
  public static double CyclesPerSecond() {
    double[] all = new double[5];
    for (int i = 0; i < 5; i++) {
      ulong a, b; Stopwatch w = Stopwatch.StartNew(); QueryThreadCycleTime(GetCurrentThread(), out a);
      while (w.ElapsedMilliseconds < 200) { }
      QueryThreadCycleTime(GetCurrentThread(), out b); all[i] = (b - a) / w.Elapsed.TotalSeconds;
    }
    Array.Sort(all); return all[2];
  }

  // All programs, from one question to Windows. This also works for programs that run as administrator.
  public static List<One> Programs() {
    int n = 4 << 20, need; IntPtr p = Marshal.AllocHGlobal(n);
    try {
      int r = NtQuerySystemInformation(5, p, n, out need);
      if (r != 0) throw new Exception("Windows gave no list of programs: " + r);
      List<One> all = new List<One>(); long at = 0;
      while (true) {
        IntPtr q = new IntPtr(p.ToInt64() + at); One o = new One();
        o.Id = (int)Marshal.ReadInt64(q, 80); o.Memory = Marshal.ReadInt64(q, 8);
        // The cycles of the processor. The times beside them come in ticks of about 16 ms, and can miss a light program.
        o.Time = Marshal.ReadInt64(q, 24);
        int len = (ushort)Marshal.ReadInt16(q, 56); IntPtr name = Marshal.ReadIntPtr(q, 64);
        o.Name = len == 0 ? "" : Marshal.PtrToStringUni(name, len / 2); all.Add(o);
        int next = Marshal.ReadInt32(q, 0); if (next == 0) return all; at += next;
      }
    } finally { Marshal.FreeHGlobal(p); }
  }
  // The console window that this script started last. Every other conhost.exe belongs to somebody else.
  public static int Started;
  public static List<One> Named(string[] names, HashSet<int> before) {
    List<One> found = new List<One>();
    foreach (One o in Programs()) if (!before.Contains(o.Id)) foreach (string n in names)
      if (string.Equals(o.Name, n, StringComparison.OrdinalIgnoreCase)) {
        if (n != "conhost.exe" || o.Id == Started) found.Add(o); break; }
    return found;
  }
  public static HashSet<int> Ids() { HashSet<int> s = new HashSet<int>(); foreach (One o in Programs()) s.Add(o.Id); return s; }

  // The largest visible window of these programs.
  public static IntPtr Window(HashSet<int> ids) {
    IntPtr best = IntPtr.Zero; long size = 200 * 200;
    EnumWindows(delegate(IntPtr w, IntPtr x) {
      int id; GetWindowThreadProcessId(w, out id); R r;
      if (ids.Contains(id) && IsWindowVisible(w) && GetWindowRect(w, out r)) {
        long a = (long)(r.Rr - r.L) * (r.B - r.T); if (a > size) { size = a; best = w; } }
      return true; }, IntPtr.Zero);
    return best;
  }
  // Windows only lets a program change what is in front after a key, so this taps one that does nothing.
  public static void Front(IntPtr w) {
    SetWindowPos(w, new IntPtr(-1), 0, 0, 0, 0, 0x13); if (InFront(w)) return;
    keybd_event(0x87, 0, 0, IntPtr.Zero); keybd_event(0x87, 0, 2, IntPtr.Zero); SetForegroundWindow(w); }
  public static bool InFront(IntPtr w) {
    IntPtr f = GetForegroundWindow(); if (f == w) return true; if (f == IntPtr.Zero) return false;
    int a, b; GetWindowThreadProcessId(f, out a); GetWindowThreadProcessId(w, out b); return a == b; }
  public static string WhoIsInFront() {
    IntPtr f = GetForegroundWindow(); if (f == IntPtr.Zero) return "nothing"; int id; GetWindowThreadProcessId(f, out id);
    foreach (One o in Programs()) if (o.Id == id) return o.Name; return "unknown"; }
  public static void Size(IntPtr w) { SetWindowPos(w, new IntPtr(-1), 60, 60, 1200, 800, 0x10); }
  public static void Close(IntPtr w) { PostMessage(w, 0x10, IntPtr.Zero, IntPtr.Zero); }

  // Takes pictures of the window until `until` ms, and counts in each how many dots differ clearly from the one on
  // their left. A list full of letters has many such dots, an empty window or one with a logo has few.
  public static List<Look> Watch(IntPtr w, Stopwatch clock, double until, string picture) {
    List<Look> looks = new List<Look>(); IntPtr screen = GetDC(IntPtr.Zero), dc = CreateCompatibleDC(screen);
    int cw = 0, ch = 0; IntPtr bits = IntPtr.Zero, map = IntPtr.Zero, old = IntPtr.Zero; int[] row = null;
    while (clock.Elapsed.TotalMilliseconds < until) {
      R r; if (!GetWindowRect(w, out r)) break; int ww = r.Rr - r.L, hh = r.B - r.T; if (ww < 50 || hh < 50) continue;
      if (ww != cw || hh != ch) {
        if (map != IntPtr.Zero) { SelectObject(dc, old); DeleteObject(map); }
        H h = new H(); h.size = 40; h.w = ww; h.h = -hh; h.planes = 1; h.bits = 32;
        map = CreateDIBSection(dc, ref h, 0, out bits, IntPtr.Zero, 0); old = SelectObject(dc, map); cw = ww; ch = hh; row = new int[ww];
      }
      BitBlt(dc, 0, 0, ww, hh, screen, r.L, r.T, 0x40CC0020); double ms = clock.Elapsed.TotalMilliseconds; int edges = 0;
      for (int y = 0; y < hh; y += 3) {
        Marshal.Copy(new IntPtr(bits.ToInt64() + (long)y * ww * 4), row, 0, ww);
        for (int x = 1; x < ww; x++) if (Math.Abs(((row[x] >> 8) & 255) - ((row[x - 1] >> 8) & 255)) > 40) edges++;
      }
      Look l = new Look(); l.Ms = ms; l.Edges = edges; l.InFront = InFront(w); looks.Add(l);
    }
    if (!string.IsNullOrEmpty(picture) && map != IntPtr.Zero) Save(picture, bits, cw, ch);
    if (map != IntPtr.Zero) { SelectObject(dc, old); DeleteObject(map); } DeleteDC(dc); ReleaseDC(IntPtr.Zero, screen); return looks;
  }
  static void Save(string path, IntPtr bits, int w, int h) {
    byte[] all = new byte[w * h * 4]; Marshal.Copy(bits, all, 0, all.Length);
    using (BinaryWriter f = new BinaryWriter(File.Create(path))) {
      f.Write((byte)66); f.Write((byte)77); f.Write(54 + all.Length); f.Write(0); f.Write(54); f.Write(40); f.Write(w); f.Write(-h);
      f.Write((short)1); f.Write((short)32); f.Write(0); f.Write(all.Length); f.Write(0); f.Write(0); f.Write(0); f.Write(0); f.Write(all); }
  }
}
'@

function New-Rival($name, $file, $words, $names, $note) {
  [pscustomobject]@{ Name = $name; File = $file; Words = $words; Names = $names; Note = $note }
}
$rivals = @(
  (New-Rival "Noirometer" "$here\rivals\noirometer\noirometer.exe" "" @("noirometer.exe") "built from this repository"),
  (New-Rival "Windows Task Manager" "$env:SystemRoot\System32\taskmgr.exe" "" @("Taskmgr.exe") "comes with Windows"),
  (New-Rival "System Informer" "$here\rivals\systeminformer\SystemInformer.exe" "-settings `"$here\rivals\si-settings.json`"" @("SystemInformer.exe") "from its portable ZIP, without its first question, online checks and update check"),
  (New-Rival "WinRust Task Manager" "$here\rivals\winrust\rtaskmgr-win32.exe" "" @("rtaskmgr-win32.exe") "built by us from its source, not installed"),
  (New-Rival "btop4win" "$env:SystemRoot\System32\conhost.exe" "`"$here\rivals\btop4win\btop4win.exe`"" @("btop4win.exe", "conhost.exe") "in the plain console of Windows, whose memory and work are counted too"),
  (New-Rival "Terminal version of Noirometer" "$env:SystemRoot\System32\conhost.exe" "`"$here\rivals\noirometer-terminal\noirometer-terminal.exe`"" @("noirometer-terminal.exe", "conhost.exe") "in the plain console of Windows, whose memory and work are counted too")
)
# These two run in the console, so their own file isn't the one that is started.
$inConsole = @{ "btop4win" = "$here\rivals\btop4win\btop4win.exe"; "Terminal version of Noirometer" = "$here\rivals\noirometer-terminal\noirometer-terminal.exe" }
if ($Locked) { $rivals = @($rivals | Where-Object { $_.Name -notlike "Windows*" }) }
if ($Only) { $rivals = @($rivals | Where-Object { $_.Name -like "*$Only*" }) }
$rivals = @($rivals | Where-Object {
  $needed = if ($inConsole[$_.Name]) { $inConsole[$_.Name] } else { $_.File }
  $there = Test-Path $needed; if (-not $there) { Write-Host "left out, because it isn't there: $($_.Name)" }; $there })

function Open-Rival($r) {
  $before = [Race]::Ids()
  $p = New-Object System.Diagnostics.ProcessStartInfo $r.File, $r.Words
  $p.UseShellExecute = $false; $p.WorkingDirectory = Split-Path -Parent $r.File
  $clock = [System.Diagnostics.Stopwatch]::StartNew()
  [Race]::Started = [System.Diagnostics.Process]::Start($p).Id
  $window = [IntPtr]::Zero; $shown = 0
  while ($clock.ElapsedMilliseconds -lt 15000) {
    $ids = New-Object 'System.Collections.Generic.HashSet[int]'
    foreach ($o in [Race]::Named($r.Names, $before)) { [void]$ids.Add($o.Id) }
    $window = [Race]::Window($ids)
    if ($window -ne [IntPtr]::Zero) { $shown = $clock.Elapsed.TotalMilliseconds; break }
  }
  if ($window -eq [IntPtr]::Zero) { Close-Rival $r $window $before; throw "$($r.Name) showed no window in 15 seconds" }
  if (-not $Locked) { [Race]::Front($window) }
  [pscustomobject]@{ Clock = $clock; Window = $window; Shown = $shown; Before = $before }
}
function Close-Rival($r, $window, $before) {
  if ($window -ne [IntPtr]::Zero) { [Race]::Close($window) }
  for ($i = 0; $i -lt 20 -and [Race]::Named($r.Names, $before).Count; $i++) { Start-Sleep -Milliseconds 100 }
  # Only programs that this script started.
  foreach ($o in [Race]::Named($r.Names, $before)) { Stop-Process -Id $o.Id -Force -ErrorAction SilentlyContinue }
  Start-Sleep -Milliseconds 1200
}
function Get-Use($r, $before) {
  $m = 0; $t = 0; foreach ($o in [Race]::Named($r.Names, $before)) { $m += $o.Memory; $t += $o.Time }
  [pscustomobject]@{ Memory = $m; Time = $t }
}
$rows = New-Object System.Collections.ArrayList
$others = New-Object System.Collections.ArrayList
$curve = New-Object System.Collections.ArrayList
# `front` is how much of the time the window was in front, in percent. Runs below 99 don't count in the summary.
function Add-Row($who, $what, $value, $unit, $front = 100) {
  [void]$rows.Add([pscustomobject]@{ who = $who; what = $what; value = [math]::Round($value, 2); unit = $unit; front = [math]::Round($front, 1); counts = $front -ge 99 })
  $late = if ($front -lt 99) { "THROWN OUT, in front only {0:n0}%" -f $front } else { "" }
  Write-Host ("{0,-22} {1,-34} {2,10:n2} {3} {4}" -f $who, $what, $value, $unit, $late)
}
# Waits, looks twice a second whether the window is in front, and gives back how often it was.
function Wait-InFront($r, $window, $seconds) {
  if ($Locked) { Start-Sleep -Seconds $seconds; return 100 }
  $clock = [System.Diagnostics.Stopwatch]::StartNew(); $all = 0; $good = 0
  while ($clock.Elapsed.TotalSeconds -lt $seconds) {
    $all++
    if ([Race]::InFront($window)) { $good++ } else { [void]$others.Add("$($r.Name): $([Race]::WhoIsInFront())"); [Race]::Front($window) }
    Start-Sleep -Milliseconds 500
  }
  100 * $good / $all
}
function Measure-Work($r, $seconds, $label) {
  for ($try = 0; $try -lt 3; $try++) {
    $o = Open-Rival $r
    try {
      [Race]::Size($o.Window); if (-not $Locked) { [Race]::Front($o.Window) }; [void](Wait-InFront $r $o.Window $rest)
      $a = Get-Use $r $o.Before; $clock = [System.Diagnostics.Stopwatch]::StartNew()
      $front = Wait-InFront $r $o.Window $seconds
      $b = Get-Use $r $o.Before; $s = $clock.Elapsed.TotalSeconds
      Add-Row $r.Name "memory $label" ($a.Memory / 1MB) "MB" $front
      Add-Row $r.Name "memory at the end $label" ($b.Memory / 1MB) "MB" $front
      Add-Row $r.Name "processor $label" (($b.Time - $a.Time) / $cycles / $s * 100) "% of one core" $front
    } finally { Close-Rival $r $o.Window $o.Before }
    if ($front -ge 99) { return }
  }
}

# Nobody may be at the PC, so a rival that fails is left out from then on, and the others go on.
$broken = @{}
function Try-Rival($r, $what) {
  if ($broken[$r.Name]) { return }
  try { & $what } catch {
    $broken[$r.Name] = "$_"
    Write-Host "$($r.Name) is left out from here on: $_"
    Add-Content -Encoding UTF8 (Join-Path $Out "left-out.txt") "$($r.Name): $_"
  }
}

foreach ($r in $rivals) { foreach ($n in $r.Names) {
  if ($n -ne "conhost.exe" -and [Race]::Named(@($n), (New-Object 'System.Collections.Generic.HashSet[int]')).Count) { throw "$n is running already. Close it first." } } }
$me = New-Object Security.Principal.WindowsPrincipal ([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $Locked -and -not $me.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
  throw "Start this as administrator. The Task Manager of Windows runs as one, and nobody else may close it." }
[void][Race]::SetProcessDPIAware()
$cycles = [Race]::CyclesPerSecond()
New-Item -ItemType Directory -Force $Out | Out-Null
if (Test-Path "$here\rivals\systeminformer") {
  # At its first start it asks whether it may check files online, and takes a closed window for a yes. So that's off here.
  Set-Content -Encoding ASCII "$here\rivals\si-settings.json" '{"OnlineChecks.PartnerPromptShown": "1", "OnlineChecks.EnableScanning": "0", "KsiEnable": "0", "UpdateChecker.PromptStart": "0"}'
}
if (Test-Path "$here\rivals\btop4win") { Set-Content -Encoding ASCII "$here\rivals\btop4win\btop.conf" "update_ms = 1000" }

# What the rivals remember is put back at the end.
$kept = @("$env:LOCALAPPDATA\Microsoft\Windows\TaskManager", "$env:APPDATA\rtaskmgr")
$safe = Join-Path $Out "settings-before"; New-Item -ItemType Directory -Force $safe | Out-Null
$had = @{}
foreach ($k in $kept) { $had[$k] = Test-Path $k; if ($had[$k]) { Copy-Item -Recurse -Force $k (Join-Path $safe (Split-Path -Leaf $k)) } }
$crowd = $null
try {
  $os = Get-CimInstance Win32_OperatingSystem; $cpu = @(Get-CimInstance Win32_Processor)[0]
  "$($cpu.Name), $($cpu.NumberOfCores) cores, $([math]::Round($os.TotalVisibleMemorySize / 1MB)) GB, $($os.Caption) $($os.Version), $([Race]::Programs().Count) programs at the start" |
    Tee-Object (Join-Path $Out "machine.txt")

  foreach ($r in $rivals) { Try-Rival $r {
    $folder = if ($r.Name -like "Windows*") { $r.File } elseif ($inConsole[$r.Name]) { Split-Path -Parent $inConsole[$r.Name] } else { Split-Path -Parent $r.File }
    Add-Row $r.Name "size on the disk" ((Get-Item $folder | ForEach-Object { if ($_.PSIsContainer) { Get-ChildItem -Recurse -File $_.FullName } else { $_ } } | Measure-Object Length -Sum).Sum / 1MB) "MB"
  } }
  # In turn, so that anything that changes on the PC meanwhile hits all of them.
  for ($i = 0; $i -le $opens; $i++) { foreach ($r in $rivals) { Try-Rival $r { for ($try = 0; $try -lt 3; $try++) {
    $o = Open-Rival $r
    try {
      if ($Locked) {
        $label = if ($i -eq 0) { "first " } else { "" }
        Add-Row $r.Name ($label + "window") $o.Shown "ms"
        Start-Sleep -Seconds 2
        break
      }
      $picture = if ($i -eq 0) { Join-Path $Out ($r.Name + ".bmp") } else { $null }
      $looks = [Race]::Watch($o.Window, $o.Clock, $o.Shown + 3000, $picture)
      $last = @($looks | Select-Object -Last 10 | ForEach-Object { $_.Edges } | Sort-Object)
      if (-not $last.Count) { throw "$($r.Name): no pictures" }
      $full = $last[[math]::Floor($last.Count / 2)]
      # At 40% of the detail the names are readable, as pictures of two rivals showed. At 90% the slow columns are there too.
      $names = @($looks | Where-Object { $_.Edges -ge 0.4 * $full })[0]
      $ready = @($looks | Where-Object { $_.Edges -ge 0.9 * $full })[0]
      foreach ($l in $looks) { [void]$curve.Add([pscustomobject]@{ who = $r.Name; round = $i; try = $try; ms = [math]::Round($l.Ms, 1); detail = $l.Edges; front = $l.InFront }) }
      $after = @($looks | Where-Object { $_.Ms -ge $names.Ms })
      $front = 100 * @($after | Where-Object { $_.InFront }).Count / $after.Count
      if ($front -lt 99) { [void]$others.Add("$($r.Name), opening: $([Race]::WhoIsInFront())") }
      # The first round is kept apart, because the program may still have to come from the disk.
      $label = if ($i -eq 0) { "first " } else { "" }
      Add-Row $r.Name ($label + "window") $o.Shown "ms" $front
      Add-Row $r.Name ($label + "names readable") $names.Ms "ms" $front
      Add-Row $r.Name ($label + "all filled in") $ready.Ms "ms" $front
    } finally { Close-Rival $r $o.Window $o.Before }
    if ($front -ge 99) { break }
  } } } }
  for ($i = 0; $i -lt $works; $i++) { foreach ($r in $rivals) { Try-Rival $r { Measure-Work $r $watch "as it is" } } }

  function Read-List($label) {
    foreach ($e in "live_na.exe", "live_rs.exe", "live_rs.exe", "live_na.exe") { "$label $e $(try { & "$here\$e" 500 } catch { "failed: $_" })" | Tee-Object -Append (Join-Path $Out "reading.txt") }
  }
  Read-List "as it is"
  foreach ($n in $crowds) {
    $p = New-Object System.Diagnostics.ProcessStartInfo "$here\crowd.exe", "$n"
    $p.UseShellExecute = $false; $p.RedirectStandardInput = $true; $p.RedirectStandardOutput = $true; $p.CreateNoWindow = $true
    $crowd = [System.Diagnostics.Process]::Start($p); $crowd.StandardOutput.ReadLine() | Out-Null; Start-Sleep -Seconds 5
    Read-List "$n more"
    foreach ($r in $rivals) { Try-Rival $r { Measure-Work $r $crowdWatch "with $n more programs" } }
    $crowd.StandardInput.WriteLine(); [void]$crowd.WaitForExit(30000); $crowd = $null; Start-Sleep -Seconds 5
  }
} finally {
  if ($crowd) { $crowd.StandardInput.WriteLine(); [void]$crowd.WaitForExit(30000) }
  $curve | Export-Csv -NoTypeInformation -Encoding UTF8 (Join-Path $Out "detail.csv")
  $rows | Export-Csv -NoTypeInformation -Encoding UTF8 (Join-Path $Out "raw.csv")
  foreach ($k in $kept) {
    $copy = Join-Path $safe (Split-Path -Leaf $k)
    if ($had[$k]) { Copy-Item -Recurse -Force "$copy\*" $k } elseif (Test-Path $k) { Remove-Item -Recurse -Force $k }
  }
}
$others | Group-Object | ForEach-Object { "$($_.Count) times in front instead of $($_.Name)" } | Tee-Object (Join-Path $Out "front.txt")
$rows | Where-Object { $_.counts } | Group-Object who, what | ForEach-Object {
  $v = @($_.Group.value | Sort-Object)
  [pscustomobject]@{ who = $_.Group[0].who; what = $_.Group[0].what; middle = $v[[math]::Floor($v.Count / 2)]; least = $v[0]; most = $v[-1]; times = $v.Count; unit = $_.Group[0].unit }
} | Tee-Object -Variable table | Format-Table -AutoSize
$table | Export-Csv -NoTypeInformation -Encoding UTF8 (Join-Path $Out "summary.csv")
Write-Host "Saved in $Out"
