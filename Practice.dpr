program Practice;

uses
  Vcl.Forms,
  uData in 'Source\Data\uData.pas' {dmCinema: TDataModule},
  uCatalogFrame in 'Source\Frames\uCatalogFrame.pas' {CatalogFrame: TFrame},
  uFilmService in 'Source\Services\uFilmService.pas',
  uFilmCard in 'Source\Forms\uFilmCard.pas' {frmFilmCard},
  uMain in 'Source\Forms\uMain.pas' {frmMain},
  uClasses in 'Source\Models\uClasses.pas';

{$R *.res}

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.CreateForm(TdmCinema, dmCinema);
  Application.CreateForm(TfrmMain, frmMain);
  Application.Run;
end.
