program Practice;

uses
  Vcl.Forms,
  uMain in 'Source\Forms\uMain.pas' {frmMain},
  uClasses in 'Source\Models\uClasses.pas';

{$R *.res}

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.CreateForm(TfrmMain, frmMain);
  Application.Run;
end.
