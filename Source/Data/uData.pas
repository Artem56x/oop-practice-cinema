unit uData;

interface

uses
  System.SysUtils, System.Classes, Data.DB, Data.Win.ADODB;

type
  TdmCinema = class(TDataModule)
    conCinema: TADOConnection;
  private
    function DatabasePath: string;
  public
    function Connect: string;
  end;

var
  dmCinema: TdmCinema;

implementation

{$R *.dfm}

// Для сборок Delphi поднимаемся из Win32/Win64 и Debug/Release к корню.
// При запуске из отдельной папки ищем DB рядом с EXE.
function TdmCinema.DatabasePath: string;
var
  Folder, Config, Platform: string;
begin
  Folder := ExcludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0)));
  Config := ExtractFileName(Folder);
  Platform := ExtractFileName(ExtractFileDir(Folder));
  if (SameText(Config, 'Debug') or SameText(Config, 'Release')) and
     (SameText(Platform, 'Win32') or SameText(Platform, 'Win64')) then
    Folder := ExtractFileDir(ExtractFileDir(Folder));
  Result := IncludeTrailingPathDelimiter(Folder) + 'DB\base.accdb';
end;

// Открываем существующую базу. При ошибке передаём детали форме.
function TdmCinema.Connect: string;
const
  Providers: array[0..1] of string =
    ('Microsoft.ACE.OLEDB.12.0', 'Microsoft.ACE.OLEDB.16.0');
var
  ProviderName, Errors: string;
begin
  Result := DatabasePath;
  if not FileExists(Result) then
    raise Exception.Create('Файл базы данных не найден.' + sLineBreak + Result);
  if conCinema.Connected then
    Exit;
  Errors := '';
  for ProviderName in Providers do
  begin
    try
      conCinema.ConnectionString := 'Provider=' + ProviderName +
        ';Data Source="' + Result + '";Persist Security Info=False;';
      conCinema.Open;
      Exit;
    except
      on E: Exception do
        Errors := Errors + sLineBreak + ProviderName + ' — ' + E.Message;
    end;
  end;
  raise Exception.CreateFmt('Не удалось открыть базу данных (Win%d).%s%s%s',
    [SizeOf(Pointer) * 8, sLineBreak, Result, Errors]);
end;

end.
