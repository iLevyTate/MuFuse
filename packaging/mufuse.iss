; The MuFuse installer for Windows (015 decision 32): per user, no admin rights.
; Built by .github/workflows/installer.yml; by hand, after the engine, the app and the runtime are
; in place: "C:\Program Files (x86)\Inno Setup 6\ISCC.exe" /DAppVersion=0.1.0 packaging\mufuse.iss

#ifndef AppVersion
  #define AppVersion "0.1.0"
#endif

[Setup]
AppId={{8F2E6C1A-5B7D-4E8A-9C3F-2D1B0A9E7F64}
AppName=MuFuse
AppVersion={#AppVersion}
AppPublisher=MuFuse contributors
AppPublisherURL=https://github.com/iLevyTate/MuFuse
DefaultDirName={localappdata}\Programs\MuFuse
DisableDirPage=yes
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
OutputDir=..\dist
OutputBaseFilename=MuFuse-Setup-{#AppVersion}
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
SetupIconFile=..\app\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\mufuse_strip.exe
LicenseFile=..\LICENSE
CloseApplications=yes

[Messages]
WelcomeLabel2=This installs MuFuse on your computer.%n%nMuFuse describes your own headband signals against your own usual. It is not a medical device, and it is not an official Muse application.%n%nEverything it keeps stays on this computer, encrypted.

[Files]
Source: "..\app\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: recursesubdirs ignoreversion
Source: "..\dist\mufuse-engine\*"; DestDir: "{app}\engine"; Flags: recursesubdirs ignoreversion
Source: "..\build\runtime\*"; DestDir: "{app}\runtime"; Flags: recursesubdirs ignoreversion

[Icons]
Name: "{autoprograms}\MuFuse"; Filename: "{app}\mufuse_strip.exe"
Name: "{autodesktop}\MuFuse"; Filename: "{app}\mufuse_strip.exe"; Tasks: desktopicon

[Tasks]
Name: "desktopicon"; Description: "A shortcut on the desktop"; Flags: unchecked

[Run]
Filename: "{app}\mufuse_strip.exe"; Description: "Start MuFuse"; Flags: nowait postinstall skipifsilent

[UninstallRun]
; Delete everything (015 decision 5), only when the person says yes below.
Filename: "{app}\engine\mufuse-engine.exe"; Parameters: "forget --all --yes"; Flags: runhidden waituntilterminated; RunOnceId: "MuFuseForget"; Check: WantForget

[Code]
var
  Forget: Boolean;

function InitializeUninstall(): Boolean;
begin
  // A silent uninstall never asks and always keeps the data: MsgBox ignores /SUPPRESSMSGBOXES and
  // would wait for an answer nobody sees, and deleting must be a choice someone made.
  if UninstallSilent() then
    Forget := False
  else
    Forget := SuppressibleMsgBox('Also delete everything MuFuse kept on this computer: recordings, ' +
      'check-ins, journal, chat, settings and the key that encrypts them? Downloaded models are kept.',
      mbConfirmation, MB_YESNO or MB_DEFBUTTON2, IDNO) = IDYES;
  Result := True;
end;

function WantForget(): Boolean;
begin
  Result := Forget;
end;
