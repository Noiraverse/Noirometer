; The installer, made with Inno Setup 6: https://jrsoftware.org/isinfo.php
; Build Noirometer first. The README says how.

#define Handle FileOpen(SourcePath + "..\version.txt")
#define Version Trim(FileRead(Handle))
#expr FileClose(Handle)

[Setup]
; Never change this, or Windows takes a new version for another program.
AppId={{8F0B1D52-6C0E-4B7B-9C39-5A1D2E7F4C16}
AppName=Noirometer
AppVersion={#Version}
AppVerName=Noirometer {#Version}
AppPublisher=Noiraverse
AppPublisherURL=https://github.com/Noiraverse/Noirometer
AppSupportURL=https://github.com/Noiraverse/Noirometer/issues
AppUpdatesURL=https://github.com/Noiraverse/Noirometer/releases
VersionInfoVersion={#Version}
; It installs for one person, so Windows doesn't ask for an administrator. With /ALLUSERS it does, and installs for everyone.
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=commandline
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0
DefaultDirName={autopf}\Noirometer
DisableDirPage=auto
DisableProgramGroupPage=yes
DisableReadyPage=yes
; A new version closes the old one if it is open. Nothing in it can be lost.
CloseApplications=force
WizardStyle=modern
SetupIconFile=noirometer.ico
UninstallDisplayIcon={app}\noirometer.exe
UninstallDisplayName=Noirometer
OutputDir=..\build
OutputBaseFilename=Noirometer-Setup
Compression=lzma2
SolidCompression=yes

[Tasks]
Name: desktopicon; Description: "{cm:CreateDesktopIcon}"; Flags: unchecked

[Files]
Source: "..\build\noirometer.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\LICENSE"; DestDir: "{app}"; DestName: "LICENSE.txt"; Flags: ignoreversion
Source: "..\libraries\noice\NOTICES.txt"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{autoprograms}\Noirometer"; Filename: "{app}\noirometer.exe"
Name: "{autodesktop}\Noirometer"; Filename: "{app}\noirometer.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\noirometer.exe"; Description: "{cm:LaunchProgram,Noirometer}"; Flags: nowait postinstall skipifsilent

[UninstallDelete]
; What it keeps for the next time, such as the place of its window.
Type: files; Name: "{userappdata}\Noirometer\settings.txt"
Type: dirifempty; Name: "{userappdata}\Noirometer"

[Code]
function InitializeUninstall(): Boolean;
begin
  Result := True;
  while Result and CheckForMutexes('NoirometerIsOpen') do
    Result := SuppressibleMsgBox('Noirometer is still open. Close it, then choose OK.', mbError, MB_OKCANCEL, IDCANCEL) = IDOK;
end;
