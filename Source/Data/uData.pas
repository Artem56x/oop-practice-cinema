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
    procedure PrepareQuery;
    procedure CalcFilmFields(DataSet: TDataSet);
    procedure GenreText(Sender: TField; var Text: string; DisplayText: Boolean);
    function ProjectRoot: string;
    function SettingsFile: string;
    procedure OpenFile(const FileName: string);
    procedure CheckSchema;
  public
    function StartupPath: string;
    function DefaultPath: string;
    procedure SavePath(const FileName: string);
    procedure Connect(const FileName: string);
    procedure ShowAllFilms;
    procedure ChangeGenre(const Operation: string; AID: Integer;
      const OldName, ProposedName: string);
    procedure GenreChoices(Items: TStrings);
    procedure FilterFilms(const AField, AText: string; const F: TFilmFilter);
    procedure OpenCatalog;
    procedure OpenGenreFilms(AShowAll: Boolean);
  end;

var
  dmCinema: TdmCinema;

implementation

uses System.IniFiles, uClasses;

{$R *.dfm}

// Для сборок Delphi поднимаемся из Win32/Win64 и Debug/Release к корню.
// При запуске из отдельной папки ищем DB рядом с EXE.
function TdmCinema.ProjectRoot: string;
var
  Folder, Config, Platform: string;
begin
  Folder := ExcludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0)));
  Config := ExtractFileName(Folder);
  Platform := ExtractFileName(ExtractFileDir(Folder));
  if (SameText(Config, 'Debug') or SameText(Config, 'Release')) and
     (SameText(Platform, 'Win32') or SameText(Platform, 'Win64')) then
    Folder := ExtractFileDir(ExtractFileDir(Folder));
  Result := IncludeTrailingPathDelimiter(Folder);
end;

function TdmCinema.DefaultPath: string;
begin
  Result := ProjectRoot + 'DB\base.accdb';
end;

function TdmCinema.SettingsFile: string;
begin
  Result := ProjectRoot + 'Config\settings.ini';
end;

function TdmCinema.StartupPath: string;
var
  Ini: TMemIniFile;
  S: string;
begin
  Result := DefaultPath;
  if not FileExists(SettingsFile) then Exit;
  Ini := TMemIniFile.Create(SettingsFile, TEncoding.UTF8);
  try
    S := Trim(Ini.ReadString('Database', 'Path', ''));
    if S = '' then Exit;
    if ExtractFileDrive(S) = '' then S := ProjectRoot + S;
    Result := ExpandFileName(S);
  finally
    Ini.Free;
  end;
end;

// Внутри проекта сохраняем относительный путь. Остальные разделы INI сохраняются.
procedure TdmCinema.SavePath(const FileName: string);
var
  Ini: TMemIniFile;
  S, Root: string;
begin
  Root := ProjectRoot;
  S := ExpandFileName(FileName);
  if SameText(Copy(S, 1, Length(Root)), Root) then Delete(S, 1, Length(Root));
  if not ForceDirectories(ExtractFileDir(SettingsFile)) then
    raise Exception.Create('Не удалось создать папку Config.');
  Ini := TMemIniFile.Create(SettingsFile, TEncoding.UTF8);
  try
    Ini.WriteString('Database', 'Path', S);
    Ini.UpdateFile;
  finally
    Ini.Free;
  end;
end;

procedure TdmCinema.OpenFile(const FileName: string);
const
  Providers: array[0..1] of string =
    ('Microsoft.ACE.OLEDB.12.0', 'Microsoft.ACE.OLEDB.16.0');
var
  ProviderName, Errors: string;
begin
  if SameText(ExtractFileName(FileName), 'study.accdb') then
    raise Exception.Create('study.accdb предназначена для учебных запросов. Выберите основную базу.');
  if not SameText(ExtractFileExt(FileName), '.accdb') then
    raise Exception.Create('Выберите файл Access с расширением .accdb.');
  if not FileExists(FileName) then
    raise Exception.Create('Файл базы данных не найден.' + sLineBreak + FileName);
  Errors := '';
  for ProviderName in Providers do
  begin
    try
      conCinema.ConnectionString := 'Provider=' + ProviderName +
        ';Data Source="' + FileName + '";Persist Security Info=False;';
      conCinema.Open;
      Exit;
    except
      on E: Exception do
        Errors := Errors + sLineBreak + ProviderName + ' — ' + E.Message;
    end;
  end;
  raise Exception.CreateFmt('Не удалось открыть базу данных (Win%d).%s%s%s',
    [SizeOf(Pointer) * 8, sLineBreak, FileName, Errors]);
end;

// Таблицы открываются только для чтения, проверка не меняет содержимое.
procedure TdmCinema.CheckSchema;

  procedure RequireFields(Table: TADOTable; const Names: array of string);
  var
    I: Integer;
  begin
    Table.Open;
    for I := Low(Names) to High(Names) do
      if Table.FindField(Names[I]) = nil then
        raise Exception.CreateFmt('Отсутствует поле %s.%s.', [Table.TableName, Names[I]]);
  end;

begin
  RequireFields(tblGenres, ['id', 'genre_name']);
  RequireFields(tblFilms, ['id', 'title', 'director', 'release_year',
    'duration_min', 'rating', 'photo', 'genre_id', 'film_description',
    'country', 'age_category', 'film_format', 'created_at', 'is_favorite']);
end;

// Повторные попытки выполняются до создания фреймов и обработчиков.
procedure TdmCinema.Connect(const FileName: string);
begin
  try
    OpenFile(FileName);
    CheckSchema;
    OpenCatalog;
  except
    tblFilms.Close;
    tblGenres.Close;
    conCinema.Close;
    raise;
  end;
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

const
  CatalogSQL = 'SELECT F.*, G.[genre_name] AS [genre_text] FROM [Films] AS F ' +
    'LEFT JOIN [Genres] AS G ON F.[genre_id] = G.[id] WHERE 1=1';

// Значения существуют только в памяти. Длительность в Access остаётся числом минут.
procedure TdmCinema.CalcFilmFields(DataSet: TDataSet);
var
  Minutes: Integer;
begin
  DataSet.FieldByName('title_year').AsString :=
    DataSet.FieldByName('title').AsString + ' (' +
    DataSet.FieldByName('release_year').AsString + ')';
  Minutes := DataSet.FieldByName('duration_min').AsInteger;
  DataSet.FieldByName('duration_text').AsString :=
    Format('%d ч %.2d мин', [Minutes div 60, Minutes mod 60]);
end;

// Аналог Add All Fields в редакторе Delphi. Получаем реальные типы полей
// из пустой выборки ACE до первого открытия рабочего запроса.
procedure TdmCinema.PrepareQuery;
var
  Schema: TADOQuery;
  I: Integer;

  procedure AddCalculated(const AName: string; ASize: Integer);
  var
    Field: TWideStringField;
  begin
    Field := TWideStringField.Create(FSearch);
    Field.FieldName := AName;
    Field.FieldKind := fkCalculated;
    Field.Size := ASize;
    Field.DataSet := FSearch;
  end;

begin
  if Assigned(FSearch) then Exit;
  FSearch := TADOQuery.Create(Self);
  try
    FSearch.Connection := conCinema;
    FSearch.LockType := ltReadOnly;
    FSearch.CursorLocation := clUseClient;
    FSearch.CursorType := ctStatic;
    Schema := TADOQuery.Create(nil);
    try
      Schema.Connection := conCinema;
      Schema.LockType := ltReadOnly;
      Schema.SQL.Text := CatalogSQL + ' AND 1=0';
      Schema.Open;
      FSearch.FieldDefs.Assign(Schema.FieldDefs);
      for I := 0 to FSearch.FieldDefs.Count - 1 do
        FSearch.FieldDefs[I].CreateField(FSearch);
    finally
      Schema.Free;
    end;
    AddCalculated('title_year', 164);
    AddCalculated('duration_text', 32);
    FSearch.OnCalcFields := CalcFilmFields;
    (FSearch.FieldByName('rating') as TNumericField).DisplayFormat := '0.0';
  except
    FreeAndNil(FSearch);
    raise;
  end;
end;

// Перед заменой выборки отвязываем сетку и сбрасываем старое условие ADO.
procedure TdmCinema.ShowAllFilms;
begin
  if Assigned(FSearch) and (dsFilms.DataSet = FSearch) then dsFilms.DataSet := nil;
  if Assigned(FSearch) then
  begin
    if FSearch.Active then FSearch.Sort := '';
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
  SQLText := CatalogSQL;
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
  PrepareQuery;
  FSearch.SQL.Text := SQLText + ' ORDER BY F.[id]';
  if AText <> '' then BindText('needle', AText);
  if F.Country <> '' then BindText('pCountry', F.Country);
  // Небольшой допуск учитывает хвосты Single после переноса из старой базы.
  if F.MinRating >= 0 then
    FSearch.Parameters.ParamByName('pLow').Value := F.MinRating - 0.000001;
  if F.MaxRating >= 0 then
    FSearch.Parameters.ParamByName('pHigh').Value := F.MaxRating + 0.000001;
  FSearch.Open;
  FSearch.Filter := F.LocalExpr;
  FSearch.Filtered := F.LocalExpr <> '';
  dsFilms.DataSet := FSearch;
end;

// Изменяем только справочник. Запросы выполняются на рабочем подключении.
// При переименовании первичный ключ остаётся тем же.
procedure TdmCinema.ChangeGenre(const Operation: string; AID: Integer;
  const OldName, ProposedName: string);
var
  Q: TADOQuery;
  Item: TGenre;
  NewName: string;
  Used: Integer;
begin
  if (Operation <> 'create') and (Operation <> 'rename') and
     (Operation <> 'delete') then
    raise ECatalogValidation.Create('Неизвестная операция с жанром.');
  if (Operation = 'create') and (AID <> 0) then
    raise ECatalogValidation.Create('Неверный код нового жанра.');
  if (Operation <> 'create') and ((AID <= 0) or (Trim(OldName) = '')) then
    raise ECatalogValidation.Create('Выберите жанр.');
  NewName := '';
  if Operation <> 'delete' then
  begin
    Item := TGenre.Create(ProposedName);
    try
      NewName := Item.GenreName;
    finally
      Item.Free;
    end;
    if (Pos(#13, NewName) > 0) or (Pos(#10, NewName) > 0) or
       (Pos(#0, NewName) > 0) then
      raise ECatalogValidation.Create('Введите название в одну строку.');
  end;
  Q := TADOQuery.Create(nil);
  try
    Q.Connection := conCinema;
    Q.SQL.Text := 'SELECT [id], [genre_name] FROM [Genres]';
    Q.Open;
    if Operation <> 'create' then
    begin
      if not Q.Locate('id', AID, []) then
        raise ECatalogValidation.Create('Жанр уже удалён. Обновите справочник.');
      if Q.FieldByName('genre_name').AsString <> OldName then
        raise ECatalogValidation.Create('Жанр изменён в другом окне. Обновите справочник.');
    end;
    if Operation <> 'delete' then
    begin
      Q.First;
      while not Q.Eof do
      begin
        if (Q.FieldByName('id').AsInteger <> AID) and
           SameText(Trim(Q.FieldByName('genre_name').AsString), NewName) then
          raise ECatalogValidation.Create('Жанр с таким названием уже существует.');
        Q.Next;
      end;
    end;
    Q.Close;
    if Operation = 'create' then
      Q.SQL.Text := 'INSERT INTO [Genres] ([genre_name]) VALUES (:pNew)'
    else if Operation = 'rename' then
      Q.SQL.Text := 'UPDATE [Genres] SET [genre_name] = :pNew ' +
        'WHERE [id] = :pID AND [genre_name] = :pOld'
    else
    begin
      // Проверяем всю таблицу, даже если в каталоге включён фильтр.
      Q.SQL.Text := 'SELECT Count(*) AS [uses_total] FROM [Films] WHERE [genre_id] = :pUsed';
      Q.Parameters.ParamByName('pUsed').Value := AID;
      Q.Open;
      Used := Q.FieldByName('uses_total').AsInteger;
      Q.Close;
      if Used > 0 then
        raise ECatalogValidation.CreateFmt('Жанр используется. Связанных фильмов — %d. Сначала смените их жанр.', [Used]);
      // Повторяем условие в самом DELETE на случай добавления фильма между запросами.
      Q.SQL.Text := 'DELETE FROM [Genres] WHERE [id] = :pID AND [genre_name] = :pOld ' +
        'AND NOT EXISTS (SELECT * FROM [Films] WHERE [genre_id] = :pUsed)';
    end;
    if Operation <> 'delete' then Q.Parameters.ParamByName('pNew').Value := NewName;
    if Operation <> 'create' then
    begin
      Q.Parameters.ParamByName('pID').Value := AID;
      Q.Parameters.ParamByName('pOld').Value := OldName;
    end;
    if Operation = 'delete' then Q.Parameters.ParamByName('pUsed').Value := AID;
    if Q.ExecSQL = 0 then
      raise ECatalogValidation.Create('Данные изменились. Обновите справочник и проверьте жанр.');
  finally
    Q.Free;
  end;
end;

end.
