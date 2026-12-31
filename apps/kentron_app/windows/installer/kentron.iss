; Instalador do Kentron Music Hub para Windows (Inno Setup 6).
;
; Não assina: a assinatura Authenticode é do dono (certificado). Este script só
; empacota o build release e cria atalhos/desinstalador.
;
;   flutter build windows --release
;   iscc /DAppVersion=0.0.0 /DAppId=... kentron.iss
;
#ifndef AppVersion
  #define AppVersion "0.0.0"
#endif
#ifndef AppNumericVersion
  #define AppNumericVersion "0.0.0.0"
#endif

[Setup]
AppId={{8E5F3C2A-6F7B-4D8E-9C1A-2B3C4D5E6F70}
AppName=Kentron Music Hub
AppVersion={#AppVersion}
AppPublisher=Kentron
VersionInfoCompany=Kentron Music Hub
VersionInfoDescription=Kentron Music Hub installer
VersionInfoProductName=Kentron Music Hub
VersionInfoProductVersion={#AppNumericVersion}
VersionInfoProductTextVersion={#AppVersion}
VersionInfoCopyright=Copyright (C) 2026 Jeferson Lopes. Apache-2.0.
VersionInfoVersion={#AppNumericVersion}
DefaultDirName={autopf}\Kentron Music Hub
DefaultGroupName=Kentron Music Hub
DisableProgramGroupPage=yes
; Instalação por usuário (sem exigir admin) — o app é local-first.
PrivilegesRequired=lowest
OutputDir=..\..\build\windows\installer
OutputBaseFilename=KentronSetup-{#AppVersion}
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
SetupIconFile=..\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\kentron_app.exe

[Languages]
Name: "portuguese"; MessagesFile: "compiler:Languages\Portuguese.isl"
Name: "english"; MessagesFile: "compiler:Default.isl"
Name: "spanish"; MessagesFile: "compiler:Languages\Spanish.isl"

[Files]
Source: "..\..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\Kentron Music Hub"; Filename: "{app}\kentron_app.exe"
Name: "{autodesktop}\Kentron Music Hub"; Filename: "{app}\kentron_app.exe"; Tasks: desktopicon

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Run]
Filename: "{app}\kentron_app.exe"; Description: "{cm:LaunchProgram,Kentron Music Hub}"; Flags: nowait postinstall skipifsilent
