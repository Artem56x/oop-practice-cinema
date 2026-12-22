unit uData;

interface

uses
  System.SysUtils, System.Classes, Data.DB, Data.Win.ADODB;

type
  TdmCinema = class(TDataModule)
    conCinema: TADOConnection;
    tblFilms: TADOTable;
    tblGenres: TADOTable;
    dsFilms: TDataSource;
    dsGenres: TDataSource;
    tblGenreFilms: TADOTable;
    dsGenreFilms: TDataSource;
  private
    FNames: array of record
      ID: Integer;
      Genre: string;
    end;
    procedure GenreText(Sender: TField; var Text: string; DisplayText: Boolean);
    function DatabasePath: string;
  public
    function Connect: string;
    procedure OpenCatalog;
    procedure OpenGenreFilms(AShowAll: Boolean);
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

// Выводим название жанра, не сдвигая текущую запись справочника.
procedure TdmCinema.GenreText(Sender: TField; var Text: string; DisplayText: Boolean);
var
  I: Integer;
begin
  Text := '';
  if Sender.IsNull then Exit;
  Text := IntToStr(Sender.AsInteger);
  if not DisplayText then Exit;
  for I := 0 to High(FNames) do
    if FNames[I].ID = Sender.AsInteger then
    begin
      Text := FNames[I].Genre;
      Exit;
    end;
end;

// Сначала читаем справочник, затем открываем каталог для просмотра.
procedure TdmCinema.OpenCatalog;
var
  N: Integer;
begin
  tblGenreFilms.Close;
  tblFilms.Close;
  tblGenres.Close;
  SetLength(FNames, 0);
  try
    tblGenres.Open;
    tblGenres.First;
    while not tblGenres.Eof do
    begin
      N := Length(FNames);
      SetLength(FNames, N + 1);
      FNames[N].ID := tblGenres.FieldByName('id').AsInteger;
      FNames[N].Genre := tblGenres.FieldByName('genre_name').AsString;
      tblGenres.Next;
    end;
    tblGenres.First;
    tblFilms.Open;
    tblFilms.FieldByName('genre_id').OnGetText := GenreText;
    (tblFilms.FieldByName('rating') as TNumericField).DisplayFormat := '0.0';
  except
    tblFilms.Close;
    tblGenres.Close;
    raise;
  end;
end;

// Отдельная копия набора Films сохраняет позицию основного каталога.
procedure TdmCinema.OpenGenreFilms(AShowAll: Boolean);
begin
  tblGenreFilms.Close;
  tblGenreFilms.MasterSource := nil;
  tblGenreFilms.MasterFields := '';
  tblGenreFilms.IndexFieldNames := '';
  if not AShowAll then
  begin
    tblGenreFilms.MasterSource := dsGenres;
    tblGenreFilms.IndexFieldNames := 'genre_id';
    tblGenreFilms.MasterFields := 'id';
  end;
  // При каждом открытии ADO заново создаёт динамические поля.
  tblGenreFilms.Open;
  tblGenreFilms.FieldByName('genre_id').OnGetText := GenreText;
  (tblGenreFilms.FieldByName('rating') as TNumericField).DisplayFormat := '0.0';
end;

end.
