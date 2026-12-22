unit uMain;

interface

uses
  Winapi.Windows,
  Winapi.Messages,
  System.SysUtils,
  System.Variants,
  System.Classes,
  System.DateUtils,
  Vcl.Graphics,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.Dialogs,
  Vcl.StdCtrls,
  uClasses;

type
  TfrmMain = class(TForm)
    lblTitle: TLabel;
    lblDirector: TLabel;
    lblReleaseYear: TLabel;
    lblDuration: TLabel;
    lblRating: TLabel;
    lblFilms: TLabel;

    edtTitle: TEdit;
    edtDirector: TEdit;
    edtReleaseYear: TEdit;
    edtDuration: TEdit;
    edtRating: TEdit;

    btnAddFilm: TButton;
    btnLoadExamples: TButton;
    btnClear: TButton;

    memFilms: TMemo;

    procedure btnAddFilmClick(Sender: TObject);
    procedure btnLoadExamplesClick(Sender: TObject);
    procedure btnClearClick(Sender: TObject);

  private
    // Очистка полей ввода
    procedure ClearInputs;

    // Проверка введённых данных
    function ValidateInputs(
      out AReleaseYear: Integer;
      out ADuration: Integer;
      out ARating: Double
    ): Boolean;

  public

  end;

var
  frmMain: TfrmMain;

implementation

{$R *.dfm}

// Очистка всех полей ввода
procedure TfrmMain.ClearInputs;
begin
  edtTitle.Clear;
  edtDirector.Clear;
  edtReleaseYear.Clear;
  edtDuration.Clear;
  edtRating.Clear;

  edtTitle.SetFocus;
end;

// Проверка корректности введённых данных
function TfrmMain.ValidateInputs(
  out AReleaseYear: Integer;
  out ADuration: Integer;
  out ARating: Double
): Boolean;
var
  RatingText: string;
  Settings: TFormatSettings;
begin
  Result := False;

  // Проверка названия фильма
  if Trim(edtTitle.Text) = '' then
  begin
    ShowMessage('Введите название фильма.');
    edtTitle.SetFocus;
    Exit;
  end;

  // Проверка имени режиссёра
  if Trim(edtDirector.Text) = '' then
  begin
    ShowMessage('Введите имя режиссёра.');
    edtDirector.SetFocus;
    Exit;
  end;

  // Проверка года выпуска
  if not TryStrToInt(
    Trim(edtReleaseYear.Text),
    AReleaseYear
  ) then
  begin
    ShowMessage('Введите корректный год выпуска.');
    edtReleaseYear.SetFocus;
    Exit;
  end;

  if (AReleaseYear < 1888) or
     (AReleaseYear > YearOf(Date) + 1) then
  begin
    ShowMessage('Недопустимый год выпуска.');
    edtReleaseYear.SetFocus;
    Exit;
  end;

  // Проверка длительности фильма
  if not TryStrToInt(
    Trim(edtDuration.Text),
    ADuration
  ) then
  begin
    ShowMessage('Введите длительность фильма в минутах.');
    edtDuration.SetFocus;
    Exit;
  end;

  if ADuration <= 0 then
  begin
    ShowMessage('Длительность должна быть больше нуля.');
    edtDuration.SetFocus;
    Exit;
  end;

  // Поддержка точки и запятой при вводе рейтинга
  Settings := TFormatSettings.Create;
  Settings.DecimalSeparator := '.';

  RatingText := StringReplace(
    Trim(edtRating.Text),
    ',',
    '.',
    [rfReplaceAll]
  );

  // Проверка рейтинга
  if not TryStrToFloat(
    RatingText,
    ARating,
    Settings
  ) then
  begin
    ShowMessage('Введите корректный рейтинг.');
    edtRating.SetFocus;
    Exit;
  end;

  if not ((ARating >= 0) and (ARating <= 10)) then
  begin
    ShowMessage('Рейтинг должен быть от 0 до 10.');
    edtRating.SetFocus;
    Exit;
  end;

  Result := True;
end;

// Создание одного объекта фильма
procedure TfrmMain.btnAddFilmClick(Sender: TObject);
var
  Film: TFilm;
  ReleaseYear: Integer;
  Duration: Integer;
  Rating: Double;
begin
  // Проверка данных перед созданием объекта
  if not ValidateInputs(
    ReleaseYear,
    Duration,
    Rating
  ) then
    Exit;

  // Создание объекта
  Film := TFilm.Create(
    Trim(edtTitle.Text),
    Trim(edtDirector.Text),
    ReleaseYear,
    Duration,
    Rating
  );

  try
    // Вывод информации об объекте
    memFilms.Lines.Add(Film.GetInfo);

    // Очистка полей после добавления
    ClearInputs;
  finally
    // Освобождение оперативной памяти
    Film.Free;
  end;
end;

// Создание массива из трёх объектов
procedure TfrmMain.btnLoadExamplesClick(Sender: TObject);
var
  Films: array[0..2] of TFilm;
  I: Integer;
begin
  // Инициализация ссылок
  for I := Low(Films) to High(Films) do
    Films[I] := nil;

  try
    // Первый фильм
    Films[0] := TFilm.Create(
      'Интерстеллар',
      'Кристофер Нолан',
      2014,
      169,
      8.7
    );

    // Второй фильм
    Films[1] := TFilm.Create(
      'Начало',
      'Кристофер Нолан',
      2010,
      148,
      8.8
    );

    // Третий фильм
    Films[2] := TFilm.Create(
      'Дюна',
      'Дени Вильнёв',
      2021,
      155,
      8.0
    );

    // Вывод информации обо всех объектах
    for I := Low(Films) to High(Films) do
    begin
      memFilms.Lines.Add(Films[I].GetInfo);
    end;

  finally
    // Освобождение всех созданных объектов
    for I := Low(Films) to High(Films) do
    begin
      Films[I].Free;
    end;
  end;
end;

// Очистка списка фильмов
procedure TfrmMain.btnClearClick(Sender: TObject);
begin
  memFilms.Clear;
  ClearInputs;
end;

end.
