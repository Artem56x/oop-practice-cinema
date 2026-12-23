unit uFilmService;

interface

uses
  System.SysUtils, Data.DB, Data.Win.ADODB, uClasses;

type
  TFilmService = class
  public
    class function FindID(C: TADOConnection; const ATitle, ADirector: string;
      AYear, ExcludeID: Integer): Integer; static;
    class procedure Validate(C: TADOConnection; DS: TDataSet); static;
    class procedure DeleteFilm(C: TADOConnection; AID: Integer); static;
  end;

implementation

// Ключ фильма состоит из трёх полей. При правке исключаем собственный ID.
class function TFilmService.FindID(C: TADOConnection; const ATitle,
  ADirector: string; AYear, ExcludeID: Integer): Integer;
var
  Q: TADOQuery;
begin
  Result := 0;
  Q := TADOQuery.Create(nil);
  try
    Q.Connection := C;
    Q.SQL.Text := 'SELECT [id] FROM [Films] WHERE [title]=:pTitle ' +
      'AND [director]=:pDirector AND [release_year]=:pYear AND [id]<>:pID';
    Q.Parameters.ParamByName('pTitle').Value := Trim(ATitle);
    Q.Parameters.ParamByName('pDirector').Value := Trim(ADirector);
    Q.Parameters.ParamByName('pYear').Value := AYear;
    Q.Parameters.ParamByName('pID').Value := ExcludeID;
    Q.Open;
    if not Q.IsEmpty then Result := Q.FieldByName('id').AsInteger;
  finally
    Q.Free;
  end;
end;

// Проверяем буфер до Post. При ошибке он остаётся доступным для исправления.
class procedure TFilmService.Validate(C: TADOConnection; DS: TDataSet);
var
  Film: TFilm;
  CurrentID, OtherID: Integer;
  Kind: string;
begin
  if DS.FieldByName('genre_id').IsNull then
    raise ECatalogValidation.Create('Выберите жанр.');
  Kind := DS.FieldByName('film_format').AsString;
  if (Kind <> '') and (Kind <> '2D') and (Kind <> '3D') then
    raise ECatalogValidation.Create('Выберите 2D или 3D.');
  if DS.FieldByName('release_year').IsNull then
    raise ECatalogValidation.Create('Введите год выпуска.');
  if DS.FieldByName('duration_min').IsNull then
    raise ECatalogValidation.Create('Введите длительность в минутах.');
  CurrentID := 0;
  if DS.State = dsEdit then CurrentID := DS.FieldByName('id').AsInteger;
  Film := TFilm.Create(DS.FieldByName('title').AsString,
    DS.FieldByName('director').AsString, DS.FieldByName('release_year').AsInteger,
    DS.FieldByName('duration_min').AsInteger);
  try
    if not DS.FieldByName('rating').IsNull then
      Film.Rating := DS.FieldByName('rating').AsFloat;
    OtherID := FindID(C, Film.Title, Film.Director, Film.ReleaseYear, CurrentID);
    if OtherID <> 0 then
      raise ECatalogValidation.CreateFmt(
        'Такой фильм уже есть в каталоге (код %d). Проверьте название, режиссёра и год.', [OtherID]);
    Film.SaveTo(DS);
  finally
    Film.Free;
  end;
end;

// Удаляем только подтверждённую запись. Файл постера остаётся на диске.
class procedure TFilmService.DeleteFilm(C: TADOConnection; AID: Integer);
var
  T: TADOTable;
begin
  T := TADOTable.Create(nil);
  try
    T.Connection := C;
    T.TableName := 'Films';
    T.LockType := ltOptimistic;
    T.Open;
    if not T.Locate('id', AID, []) then
      raise ECatalogValidation.Create('Запись не найдена.');
    T.Delete;
  finally
    T.Free;
  end;
end;

end.
