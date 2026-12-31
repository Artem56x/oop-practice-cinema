program Practice;

uses
  Vcl.Forms,
  uAbout in 'Source\Forms\uAbout.pas',
  uCinemaMenu in 'Source\Forms\uCinemaMenu.pas',
  uReportService in 'Source\Services\uReportService.pas',
  uExportService in 'Source\Services\uExportService.pas',
  uAnalyticsService in 'Source\Services\uAnalyticsService.pas',
  uAnalyticsFrame in 'Source\Frames\uAnalyticsFrame.pas' {AnalyticsFrame: TFrame},
  uQueries in 'Source\Data\uQueries.pas',
  uQueriesFrame in 'Source\Frames\uQueriesFrame.pas',
  uData in 'Source\Data\uData.pas' {dmCinema: TDataModule},
  uCatalogFrame in 'Source\Frames\uCatalogFrame.pas' {CatalogFrame: TFrame},
  uFilmService in 'Source\Services\uFilmService.pas',
  uPosterService in 'Source\Services\uPosterService.pas',
  uFilmCard in 'Source\Forms\uFilmCard.pas' {frmFilmCard},
  uCinemaGlass in 'Source\Forms\uCinemaGlass.pas',
  uMain in 'Source\Forms\uMain.pas' {frmMain},
  uClasses in 'Source\Models\uClasses.pas',
  uTrailerService in 'Source\Services\uTrailerService.pas',
  uTrailerServer in 'Source\Services\uTrailerServer.pas';

{$R *.res}

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := CinemaTitle;
  try
    ShowCinemaSplash;
    Application.CreateForm(TdmCinema, dmCinema);
  Application.CreateForm(TfrmMain, frmMain);
  finally
    HideCinemaSplash;
  end;
  Application.Run;
end.
