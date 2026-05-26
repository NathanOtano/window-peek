#define MyAppName "Window Peek"
#define MyAppExeName "WindowPeek.exe"
#define MyAppVersion "0.2.0"

[Setup]
AppId={{6D3496A0-188E-4E82-8B6D-3999D8F5E4D7}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
DefaultDirName={autopf}\Window Peek
DefaultGroupName=Window Peek
DisableProgramGroupPage=yes
OutputDir=..\dist
OutputBaseFilename=WindowPeekSetup
Compression=lzma
SolidCompression=yes
WizardStyle=modern
PrivilegesRequired=lowest
ArchitecturesInstallIn64BitMode=x64compatible
UninstallDisplayIcon={app}\{#MyAppExeName}

[Tasks]
Name: "startup"; Description: "Lancer Window Peek au demarrage de Windows"; GroupDescription: "Options:"; Flags: unchecked

[Files]
Source: "..\dist\{#MyAppExeName}"; DestDir: "{app}"; DestName: "{#MyAppExeName}"; Flags: ignoreversion

[Icons]
Name: "{group}\Window Peek"; Filename: "{app}\{#MyAppExeName}"
Name: "{group}\Uninstall Window Peek"; Filename: "{uninstallexe}"
Name: "{userstartup}\Window Peek"; Filename: "{app}\{#MyAppExeName}"; Tasks: startup

[Run]
Filename: "{app}\{#MyAppExeName}"; Description: "Lancer Window Peek"; Flags: nowait postinstall skipifsilent

[Code]
var
  ShortcutPage: TInputOptionWizardPage;

procedure InitializeWizard;
begin
  ShortcutPage := CreateInputOptionPage(
    wpSelectTasks,
    'Raccourci Window Peek',
    'Choisissez le raccourci initial.',
    'Maintenez ce raccourci pour voir la fenetre situee en dessous, puis relachez-le pour revenir a la fenetre d''origine.',
    False,
    False
  );

  ShortcutPage.Add('XButton2');
  ShortcutPage.Add('F13');
  ShortcutPage.Add('Ctrl+!');
  ShortcutPage.Add('XButton2 + F13');
  ShortcutPage.Add('F13 + Ctrl+!');
  ShortcutPage.Add('XButton2 + F13 + Ctrl+!');
  ShortcutPage.SelectedValueIndex := 5;
end;

procedure SaveWindowPeekConfig;
var
  ConfigDir: String;
  ConfigFile: String;
  HoldKeys: String;
  CtrlBang: String;
  RunAtLogin: String;
  Contents: String;
begin
  case ShortcutPage.SelectedValueIndex of
    0:
      begin
        HoldKeys := 'XButton2';
        CtrlBang := '0';
      end;
    1:
      begin
        HoldKeys := 'F13';
        CtrlBang := '0';
      end;
    2:
      begin
        HoldKeys := '';
        CtrlBang := '1';
      end;
    3:
      begin
        HoldKeys := 'XButton2,F13';
        CtrlBang := '0';
      end;
    4:
      begin
        HoldKeys := 'F13';
        CtrlBang := '1';
      end;
  else
    begin
      HoldKeys := 'XButton2,F13';
      CtrlBang := '1';
    end;
  end;

  if WizardIsTaskSelected('startup') then
    RunAtLogin := '1'
  else
    RunAtLogin := '0';

  ConfigDir := ExpandConstant('{userappdata}\WindowPeek');
  ConfigFile := ConfigDir + '\config.ini';
  ForceDirectories(ConfigDir);

  Contents :=
    '[Shortcut]' + #13#10 +
    'HoldKeys=' + HoldKeys + #13#10 +
    'CtrlBang=' + CtrlBang + #13#10 +
    #13#10 +
    '[Startup]' + #13#10 +
    'RunAtLogin=' + RunAtLogin + #13#10;

  SaveStringToFile(ConfigFile, Contents, False);
end;

procedure CurStepChanged(CurStep: TSetupStep);
begin
  if CurStep = ssPostInstall then
    SaveWindowPeekConfig;
end;
