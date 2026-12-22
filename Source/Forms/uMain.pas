unit uMain;

interface

uses
  System.SysUtils, System.Classes, Vcl.Controls, Vcl.Forms,
  Vcl.ComCtrls, Vcl.Dialogs, Vcl.StdCtrls, uClasses;

type
  TfrmMain = class(TForm)
    pages: TPageControl;
    tabFilms: TTabSheet;
    tabGenres: TTabSheet;
    tabPractice: TTabSheet;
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
    btnAddGenre: TButton;
    memFilms: TMemo;
    sbDatabase: TStatusBar;
    procedure FormCreate(Sender: TObject);
    procedure btnAddFilmClick(Sender: TObject);
    procedure btnLoadExamplesClick(Sender: TObject);
    procedure btnClearClick(Sender: TObject);
    procedure btnAddGenreClick(Sender: TObject);
  private
    procedure ClearInputs;
    procedure ShowItem(AItem: TCatalogItem);
    function ReadFilm: TFilm;
  end;

var
  frmMain: TfrmMain;

implementation

uses
  uData, uCatalogFrame;

{$R *.dfm}

// При ошибке оставляем доступными учебные операции в памяти.
procedure TfrmMain.FormCreate(Sender: TObject);
var
  Path: string;
begin
  try
    Path := dmCinema.Connect;
    dmCinema.OpenCatalog;
    TCatalogFrame.Create(tabFilms).ShowFilms(tabFilms, dmCinema.dsFilms);
    TCatalogFrame.Create(tabGenres).ShowGenres(tabGenres, dmCinema.dsGenres);
    sbDatabase.SimpleText := Format(
      'База данных подключена — %s    |    Фильмов: %d    |    Жанров: %d',
      [Path, dmCinema.tblFilms.RecordCount, dmCinema.tblGenres.RecordCount]);
  except
    on E: Exception do
    begin
      pages.ActivePage := tabPractice;
      tabFilms.TabVisible := False;
      tabGenres.TabVisible := False;
      sbDatabase.SimpleText := 'Каталог недоступен. Работа в памяти.';
      MessageDlg(E.Message, mtError, [mbOK], 0);
    end;
  end;
end;

// Убирает введённые значения после успешного добавления.
procedure TfrmMain.ClearInputs;
begin
  edtTitle.Clear;
  edtDirector.Clear;
  edtReleaseYear.Clear;
  edtDuration.Clear;
  edtRating.Clear;
  edtTitle.SetFocus;
end;

// Один вызов для фильма и жанра. Выбор реализации делает Delphi.
procedure TfrmMain.ShowItem(AItem: TCatalogItem);
begin
  memFilms.Lines.Add(AItem.GetInfo);
end;

// Форма переводит текст в числа. Допустимые значения проверяет TFilm.
// Владельцем созданного фильма становится вызывающий метод.
function TfrmMain.ReadFilm: TFilm;
var
  ReleaseYear, Duration: Integer;
  Rating: Double;
  RatingText: string;
  Settings: TFormatSettings;
begin
  if not TryStrToInt(Trim(edtReleaseYear.Text), ReleaseYear) then
  begin
    edtReleaseYear.SetFocus;
    raise ECatalogValidation.Create('Введите год выпуска целым числом.');
  end;

  if not TryStrToInt(Trim(edtDuration.Text), Duration) then
  begin
    edtDuration.SetFocus;
    raise ECatalogValidation.Create('Введите длительность целым числом.');
  end;

  RatingText := Trim(edtRating.Text);
  if RatingText = '' then
  begin
    Result := TFilm.Create(edtTitle.Text, edtDirector.Text,
      ReleaseYear, Duration);
    Exit;
  end;

  // Принимаем оба десятичных разделителя без изменения настроек Windows.
  Settings := TFormatSettings.Create;
  Settings.DecimalSeparator := '.';
  RatingText := StringReplace(RatingText, ',', '.', [rfReplaceAll]);
  if not TryStrToFloat(RatingText, Rating, Settings) then
  begin
    edtRating.SetFocus;
    raise ECatalogValidation.Create('Введите рейтинг числом или оставьте поле пустым.');
  end;

  Result := TFilm.Create(edtTitle.Text, edtDirector.Text,
    ReleaseYear, Duration, Rating);
end;

// При ошибке ввода сохраняет значения формы для исправления.
procedure TfrmMain.btnAddFilmClick(Sender: TObject);
var
  Film: TFilm;
begin
  try
    Film := ReadFilm;
    try
      ShowItem(Film);
    finally
      Film.Free;
    end;
    ClearInputs;
  except
    on E: ECatalogValidation do
      ShowMessage(E.Message);
  end;
end;

// Запрашивает название и передаёт жанр в общий метод вывода.
procedure TfrmMain.btnAddGenreClick(Sender: TObject);
var
  GenreName: string;
  Genre: TGenre;
begin
  GenreName := '';
  if not InputQuery('Новый жанр', 'Название жанра', GenreName) then
    Exit;

  try
    Genre := TGenre.Create(GenreName);
    try
      ShowItem(Genre);
    finally
      Genre.Free;
    end;
  except
    on E: ECatalogValidation do
      ShowMessage(E.Message);
  end;
end;

// Загружает три объекта фильма, знакомые по занятию 1.2.
procedure TfrmMain.btnLoadExamplesClick(Sender: TObject);
var
  Films: array[0..2] of TFilm;
  I: Integer;
begin
  for I := Low(Films) to High(Films) do
    Films[I] := nil;

  try
    Films[0] := TFilm.Create('Интерстеллар', 'Кристофер Нолан', 2014, 169, 8.7);
    Films[1] := TFilm.Create('Начало', 'Кристофер Нолан', 2010, 148, 8.8);
    Films[2] := TFilm.Create('Дюна', 'Дени Вильнёв', 2021, 155, 8.0);
    for I := Low(Films) to High(Films) do
      ShowItem(Films[I]);
  finally
    for I := Low(Films) to High(Films) do
      Films[I].Free;
  end;
end;

// Очищает текст результата и поля формы.
procedure TfrmMain.btnClearClick(Sender: TObject);
begin
  memFilms.Clear;
  ClearInputs;
end;

end.
