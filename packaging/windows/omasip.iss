; Instalador do Omasip para Windows (Inno Setup 6).
;
; Compilado pelo workflow windows.yml:
;   ISCC /DMyAppVersion=<versão> /DSourceDir=<pasta do pacote> /O<saída> omasip.iss
#ifndef MyAppVersion
  #define MyAppVersion "0.0.0"
#endif
#ifndef SourceDir
  #define SourceDir "..\..\dist\omasip"
#endif

[Setup]
; Identifica o programa para atualizações e para o desinstalador: não mudar.
AppId={{C9A4F27B-6E1D-4D3A-8B52-3F9E1C74A820}
AppName=Omasip
AppVersion={#MyAppVersion}
AppPublisher=Higor Henrique
AppPublisherURL=https://github.com/higorhgon/omasip
AppSupportURL=https://github.com/higorhgon/omasip/issues
DefaultDirName={autopf}\Omasip
DisableProgramGroupPage=yes
; Em "Arquivos de Programas" por padrão (pede administrador); quem não tem
; permissão, ou prefere, escolhe instalar só para o próprio usuário.
PrivilegesRequired=admin
PrivilegesRequiredOverridesAllowed=dialog
DisableDirPage=no
ArchitecturesAllowed=x64compatible
; O Qt 6 pede o Windows 10 1809 ou mais novo: abaixo disso o Qt6Core.dll e o
; plugin qwindows.dll importam funções que o Windows não tem (como
; SetThreadDescription, só no kernel32 do 1703 em diante) e o Omasip nem abre.
; Melhor recusar já no instalador, com uma mensagem clara.
MinVersion=10.0.17763
ArchitecturesInstallIn64BitMode=x64compatible
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
UninstallDisplayIcon={app}\omasip.exe
UninstallDisplayName=Omasip
LicenseFile=..\..\LICENSE
OutputBaseFilename=omasip-{#MyAppVersion}-windows-x64-setup
; Fecha o Omasip aberto (ele fica na bandeja) antes de atualizar os arquivos.
CloseApplications=yes

[Languages]
; O assistente abre no idioma do Windows quando houver tradução.
Name: "brazilianportuguese"; MessagesFile: "compiler:Languages\BrazilianPortuguese.isl"
Name: "english"; MessagesFile: "compiler:Default.isl"

[Messages]
brazilianportuguese.WindowsVersionNotSupported=O Omasip precisa do Windows 10 versão 1809 ou mais novo. Atualize o Windows e rode o instalador de novo.
english.WindowsVersionNotSupported=Omasip needs Windows 10 version 1809 or later. Update Windows and run the installer again.

[CustomMessages]
brazilianportuguese.ShortcutsGroup=Atalhos:
brazilianportuguese.StartMenuIcon=Criar um atalho no menu Iniciar
brazilianportuguese.DesktopIcon=Criar um atalho na área de trabalho
brazilianportuguese.AutoStart=Abrir o Omasip ao entrar no Windows
brazilianportuguese.LaunchAfter=Abrir o Omasip
english.ShortcutsGroup=Shortcuts:
english.StartMenuIcon=Create a Start menu shortcut
english.DesktopIcon=Create a desktop shortcut
english.AutoStart=Open Omasip when signing in to Windows
english.LaunchAfter=Launch Omasip

[Tasks]
Name: "startmenuicon"; Description: "{cm:StartMenuIcon}"; GroupDescription: "{cm:ShortcutsGroup}"
Name: "desktopicon"; Description: "{cm:DesktopIcon}"; GroupDescription: "{cm:ShortcutsGroup}"
Name: "autostart"; Description: "{cm:AutoStart}"; GroupDescription: "{cm:ShortcutsGroup}"; Flags: unchecked

[Files]
Source: "{#SourceDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\Omasip"; Filename: "{app}\omasip.exe"; Tasks: startmenuicon
Name: "{autodesktop}\Omasip"; Filename: "{app}\omasip.exe"; Tasks: desktopicon
Name: "{autostartup}\Omasip"; Filename: "{app}\omasip.exe"; Tasks: autostart

[Run]
Filename: "{app}\omasip.exe"; Description: "{cm:LaunchAfter}"; Flags: nowait postinstall skipifsilent
; Uma atualização feita pelo próprio Omasip (/relaunch=1) o reabre no fim.
Filename: "{app}\omasip.exe"; Flags: nowait runasoriginaluser; Check: RelaunchRequested

[Code]
function RelaunchRequested: Boolean;
begin
  Result := ExpandConstant('{param:relaunch|0}') = '1';
end;
