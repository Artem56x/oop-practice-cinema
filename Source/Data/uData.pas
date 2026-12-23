unit uData;

interface

uses
  System.SysUtils, System.Classes, Data.DB, Data.Win.ADODB;

type
  // Числовые границы рейтинга -1 означают отсутствие ограничения.
  TFilmFilter = record
    LocalExpr, Country: string;
    MinRating, MaxRating: Double;
    PosterMode, RatingMode: Integer;
    Favorites: Boolean;
  end;

  TdmCinema = class(TDataModule)
    conCinema: TADOConnection;
    tblFilms: TADOTable;
    tblGenres: TADOTable;
    dsFilms: TDataSource;
    dsGenres: TDataSource;
    tblGenreFilms: TADOTable;
    dsGenreFilms: TDataSource;
  private
    FSearch: TADOQuery;
    FNames: array of record
      ID: Integer;
      Genre: string;
    end;
    procedure GenreText(Sender: TField; var Text: string; DisplayText: Boolean);
    function DatabasePath: string;
  public
    function Connect: string;
    procedure ShowAllFilms;
    procedure GenreChoices(Items: TStrings);
    procedure FilterFilms(const AField, AText: string; const F: TFilmFilter);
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

// Выбор жанра не перемещает указатель справочника на соседней вкладке.
procedure TdmCinema.GenreChoices(Items: TStrings);
var
  I: Integer;
begin
  for I := 0 to High(FNames) do
    Items.AddObject(FNames[I].Genre, TObject(NativeInt(FNames[I].ID)));
end;

// Перед заменой выборки отвязываем сетку и сбрасываем старое условие ADO.
procedure TdmCinema.ShowAllFilms;
begin
  if dsFilms.DataSet <> tblFilms then dsFilms.DataSet := tblFilms;
  if Assigned(FSearch) then
  begin
    FSearch.Filtered := False;
    FSearch.Filter := '';
    FSearch.Close;
  end;
end;

// SQL обрабатывает текст, пустые поля и дробные числа. Целые диапазоны,
// жанр и формат применяются к клиентскому курсору через Filter и Filtered.
procedure TdmCinema.FilterFilms(const AField, AText: string; const F: TFilmFilter);
var
  SQLText: string;

  // Символы маски, введённые пользователем, ищутся буквально.
  procedure BindText(const ParamName, S: string);
  var
    Pattern: string;
  begin
    Pattern := StringReplace(S, '[', '[[]', [rfReplaceAll]);
    Pattern := StringReplace(Pattern, '%', '[%]', [rfReplaceAll]);
    Pattern := StringReplace(Pattern, '_', '[_]', [rfReplaceAll]);
    with FSearch.Parameters.ParamByName(ParamName) do
    begin
      DataType := ftWideString;
      Size := Length(Pattern) + 2;
      Value := '%' + Pattern + '%';
    end;
  end;

begin
  if (AField <> 'title') and (AField <> 'director') then
    raise Exception.Create('Неизвестное поле поиска.');
  ShowAllFilms;
  SQLText := 'SELECT * FROM [Films] WHERE 1=1';
  if AText <> '' then SQLText := SQLText + ' AND [' + AField + '] LIKE :needle';
  if F.Country <> '' then SQLText := SQLText + ' AND [country] LIKE :pCountry';
  if F.Favorites then SQLText := SQLText + ' AND [is_favorite] <> 0';
  case F.PosterMode of
    1: SQLText := SQLText + ' AND [photo] IS NOT NULL AND Len(Trim([photo])) > 0';
    2: SQLText := SQLText + ' AND ([photo] IS NULL OR Len(Trim([photo])) = 0)';
  end;
  case F.RatingMode of
    1: SQLText := SQLText + ' AND [rating] IS NOT NULL';
    2: SQLText := SQLText + ' AND [rating] IS NULL';
  end;
  if F.MinRating >= 0 then SQLText := SQLText + ' AND [rating] >= :pLow';
  if F.MaxRating >= 0 then SQLText := SQLText + ' AND [rating] <= :pHigh';
  if (SQLText = 'SELECT * FROM [Films] WHERE 1=1') and (F.LocalExpr = '') then Exit;

  if not Assigned(FSearch) then
  begin
    FSearch := TADOQuery.Create(Self);
    FSearch.Connection := conCinema;
    FSearch.LockType := ltReadOnly;
    FSearch.CursorLocation := clUseClient;
    FSearch.CursorType := ctStatic;
  end;
  FSearch.SQL.Text := SQLText + ' ORDER BY [title], [id]';
  if AText <> '' then BindText('needle', AText);
  if F.Country <> '' then BindText('pCountry', F.Country);
  // Небольшой допуск учитывает хвосты Single после переноса из старой базы.
  if F.MinRating >= 0 then
    FSearch.Parameters.ParamByName('pLow').Value := F.MinRating - 0.000001;
  if F.MaxRating >= 0 then
    FSearch.Parameters.ParamByName('pHigh').Value := F.MaxRating + 0.000001;
  FSearch.Open;
  FSearch.FieldByName('genre_id').OnGetText := GenreText;
  (FSearch.FieldByName('rating') as TNumericField).DisplayFormat := '0.0';
  FSearch.Filter := F.LocalExpr;
  FSearch.Filtered := F.LocalExpr <> '';
  dsFilms.DataSet := FSearch;
end;

end.
