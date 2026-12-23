unit uClasses;

interface

uses
  System.SysUtils, Data.DB;

type
  // Ошибка значения, которое пользователь может исправить.
  ECatalogValidation = class(Exception);

  TCatalogItem = class
  private
    FID: Integer;
    procedure SetID(AValue: Integer);
  public
    constructor Create(AID: Integer);
    property ID: Integer read FID write SetID;
    function GetInfo: string; virtual;
  end;

  TFilm = class(TCatalogItem)
  private
    FTitle, FDirector: string;
    FReleaseYear, FDurationMin: Integer;
    FRating: Double;
    FHasRating: Boolean;
    procedure SetTitle(const AValue: string);
    procedure SetDirector(const AValue: string);
    procedure SetReleaseYear(AValue: Integer);
    procedure SetDurationMin(AValue: Integer);
    procedure SetRating(AValue: Double);
  public
    constructor Create(const ATitle, ADirector: string;
      AReleaseYear, ADurationMin: Integer); reintroduce; overload;
    constructor Create(const ATitle, ADirector: string;
      AReleaseYear, ADurationMin: Integer; ARating: Double); reintroduce; overload;

    property Title: string read FTitle write SetTitle;
    property Director: string read FDirector write SetDirector;
    property ReleaseYear: Integer read FReleaseYear write SetReleaseYear;
    property DurationMin: Integer read FDurationMin write SetDurationMin;
    property Rating: Double read FRating write SetRating;
    property HasRating: Boolean read FHasRating;

    procedure ClearRating;
    procedure SaveTo(DS: TDataSet);
    function GetInfo: string; override;
  end;

  TGenre = class(TCatalogItem)
  private
    FGenreName: string;
    procedure SetGenreName(const AValue: string);
  public
    constructor Create(const AGenreName: string); reintroduce;
    property GenreName: string read FGenreName write SetGenreName;
    function GetInfo: string; override;
  end;

implementation

uses
  System.DateUtils;

// Новый объект получает ID 0 до записи в базу.
constructor TCatalogItem.Create(AID: Integer);
begin
  inherited Create;
  ID := AID;
end;

// Отрицательных идентификаторов в каталоге нет.
procedure TCatalogItem.SetID(AValue: Integer);
begin
  if AValue < 0 then
    raise ECatalogValidation.Create('ID не может быть отрицательным.');
  FID := AValue;
end;

// Общее описание записи.
function TCatalogItem.GetInfo: string;
begin
  Result := Format('Запись № %d', [ID]);
end;

// Создаёт фильм без оценки. Присваивания вызывают методы Set...
constructor TFilm.Create(const ATitle, ADirector: string;
  AReleaseYear, ADurationMin: Integer);
begin
  inherited Create(0);
  Title := ATitle;
  Director := ADirector;
  ReleaseYear := AReleaseYear;
  DurationMin := ADurationMin;
  ClearRating;
end;

// Повторно использует конструктор с четырьмя параметрами.
constructor TFilm.Create(const ATitle, ADirector: string;
  AReleaseYear, ADurationMin: Integer; ARating: Double);
begin
  Create(ATitle, ADirector, AReleaseYear, ADurationMin);
  Rating := ARating;
end;

// Проверяет название до изменения поля.
procedure TFilm.SetTitle(const AValue: string);
begin
  if Trim(AValue) = '' then
    raise ECatalogValidation.Create('Введите название фильма.');
  if Length(Trim(AValue)) > 150 then
    raise ECatalogValidation.Create('Название длиннее 150 символов.');
  FTitle := Trim(AValue);
end;

// Проверяет имя режиссёра.
procedure TFilm.SetDirector(const AValue: string);
begin
  if Trim(AValue) = '' then
    raise ECatalogValidation.Create('Введите имя режиссёра.');
  if Length(Trim(AValue)) > 120 then
    raise ECatalogValidation.Create('Имя режиссёра длиннее 120 символов.');
  FDirector := Trim(AValue);
end;

// Допускает фильмы, выход которых назначен на следующий год.
procedure TFilm.SetReleaseYear(AValue: Integer);
begin
  if (AValue < 1888) or (AValue > YearOf(Date) + 1) then
    raise ECatalogValidation.CreateFmt('Укажите год от 1888 до %d.',
      [YearOf(Date) + 1]);
  FReleaseYear := AValue;
end;

// Длительность хранится в целых минутах.
procedure TFilm.SetDurationMin(AValue: Integer);
begin
  if AValue <= 0 then
    raise ECatalogValidation.Create('Длительность должна быть больше нуля.');
  FDurationMin := AValue;
end;

// Нулевая оценка тоже считается выставленной.
procedure TFilm.SetRating(AValue: Double);
begin
  if not ((AValue >= 0) and (AValue <= 10)) then
    raise ECatalogValidation.Create('Введите рейтинг от 0 до 10.');
  FRating := AValue;
  FHasRating := True;
end;

// Снимает оценку. Перед чтением Rating проверяйте HasRating.
procedure TFilm.ClearRating;
begin
  FHasRating := False;
  FRating := 0;
end;

// Записываем поля модели в буфер. Решение о Post принимает карточка.
procedure TFilm.SaveTo(DS: TDataSet);
begin
  DS.FieldByName('title').AsString := Title;
  DS.FieldByName('director').AsString := Director;
  DS.FieldByName('release_year').AsInteger := ReleaseYear;
  DS.FieldByName('duration_min').AsInteger := DurationMin;
  if HasRating then DS.FieldByName('rating').AsFloat := Rating
  else DS.FieldByName('rating').Clear;
end;

// Формирует описание фильма для списка.
function TFilm.GetInfo: string;
var
  RatingText: string;
begin
  if HasRating then
    RatingText := Format('%.1f', [Rating])
  else
    RatingText := 'без оценки';

  Result := Format('Фильм: %s | Режиссёр: %s | Год: %d | %d мин | Рейтинг: %s',
    [Title, Director, ReleaseYear, DurationMin, RatingText]);
end;

// Создаёт элемент справочника.
constructor TGenre.Create(const AGenreName: string);
begin
  inherited Create(0);
  GenreName := AGenreName;
end;

// Проверяет название с учётом размера поля в Access.
procedure TGenre.SetGenreName(const AValue: string);
begin
  if Trim(AValue) = '' then
    raise ECatalogValidation.Create('Введите название жанра.');
  if Length(Trim(AValue)) > 60 then
    raise ECatalogValidation.Create('Название жанра длиннее 60 символов.');
  FGenreName := Trim(AValue);
end;

// Возвращает описание жанра для того же списка.
function TGenre.GetInfo: string;
begin
  Result := 'Жанр: ' + GenreName;
end;

end.
