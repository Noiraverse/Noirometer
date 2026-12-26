; The installer, made with Inno Setup 6: https://jrsoftware.org/isinfo.php
; Build Task Radar first. The README says how.

#define Handle FileOpen(SourcePath + "..\version.txt")
#define Version Trim(FileRead(Handle))
#expr FileClose(Handle)

[Setup]
; Never change this, or Windows takes a new version for another program.
AppId={{8F0B1D52-6C0E-4B7B-9C39-5A1D2E7F4C16}
AppName=Task Radar
AppVersion={#Version}
AppVerName=Task Radar {#Version}
AppPublisher=Noiraverse
AppPublisherURL=https://github.com/Noiraverse/TaskRadar
AppSupportURL=https://github.com/Noiraverse/TaskRadar/issues
AppUpdatesURL=https://github.com/Noiraverse/TaskRadar/releases
VersionInfoVersion={#Version}
; It installs for one person, so Windows doesn't ask for an administrator. With /ALLUSERS it does, and installs for everyone.
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=commandline
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0
DefaultDirName={autopf}\Task Radar
DisableDirPage=auto
DisableProgramGroupPage=yes
DisableReadyPage=yes
; PrepareToInstall closes Task Radar. Windows' own way fails on ARM, because it also wants to end a service that has the file open.
CloseApplications=no
WizardStyle=modern
SetupIconFile=task_radar.ico
UninstallDisplayIcon={app}\TaskRadar.exe
UninstallDisplayName=Task Radar
OutputDir=..\build
OutputBaseFilename=TaskRadar-Setup
Compression=lzma2
SolidCompression=yes

[Tasks]
Name: desktopicon; Description: "{cm:CreateDesktopIcon}"; Flags: unchecked

[Files]
Source: "..\build\TaskRadar.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\LICENSE"; DestDir: "{app}"; DestName: "LICENSE.txt"; Flags: ignoreversion
Source: "..\libraries\noice\NOTICES.txt"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{autoprograms}\Task Radar"; Filename: "{app}\TaskRadar.exe"
Name: "{autodesktop}\Task Radar"; Filename: "{app}\TaskRadar.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\TaskRadar.exe"; Description: "{cm:LaunchProgram,Task Radar}"; Flags: nowait postinstall skipifsilent

[UninstallDelete]
; What it keeps for the next time, such as the place of its window.
Type: files; Name: "{userappdata}\Task Radar\settings.txt"
Type: files; Name: "{userappdata}\Task Radar\startup history.txt"
Type: dirifempty; Name: "{userappdata}\Task Radar"

[Code]
function FindWindow(Kind, Title: String): HWND;
  external 'FindWindowW@user32.dll stdcall';

{ A new version closes the old one if it is open. Nothing in it can be lost. }
function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  Tries: Integer;
  Window: HWND;
begin
  Result := '';
  Tries := 0;
  while CheckForMutexes('TaskRadarIsOpen') do begin
    if Tries = 50 then begin
      Result := 'Task Radar is still open. Close it, and then try again.';
      Exit;
    end;
    { Every window of Noice is of the kind Noice. 16 is WM_CLOSE. }
    Window := FindWindow('Noice', 'Task Radar');
    if Window <> 0 then
      PostMessage(Window, 16, 0, 0);
    Sleep(100);
    Tries := Tries + 1;
  end;
end;

function InitializeUninstall(): Boolean;
begin
  Result := True;
  while Result and CheckForMutexes('TaskRadarIsOpen') do
    Result := SuppressibleMsgBox('Task Radar is still open. Close it, then choose OK.', mbError, MB_OKCANCEL, IDCANCEL) = IDOK;
end;
