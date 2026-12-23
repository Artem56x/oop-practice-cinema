unit uMain;

interface

uses
  System.SysUtils, System.Classes, Vcl.Controls, Vcl.Forms,
  Data.DB, Vcl.ExtCtrls, Vcl.ComCtrls, Vcl.Dialogs, Vcl.StdCtrls, uClasses;

type
  TfrmMain = class(TForm)
    pages: TPageControl;
    tabFilms: TTabSheet;
    tabGenres: TTabSheet;
    pnlFilter: TPanel;
    chkAllFilms: TCheckBox;
    lblFilmCount: TLabel;
    pnlGenres: TPanel;
    splGenres: TSplitter;
    pnlGenreFilms: TPanel;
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
    procedure chkAllFilmsClick(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure btnAddFilmClick(Sender: TObject);
    procedure btnLoadExamplesClick(Sender: TObject);
    procedure btnClearClick(Sender: TObject);
    procedure btnAddGenreClick(Sender: TObject);
  private
    FPhotoFolder, FDatabasePath: string;
    FSearchField, FSearchMode: TComboBox;
    FSearchText: TEdit;
    FSearchInfo: TLabel;
    FSearchTimer: TTimer;
    procedure CreateSearchBar;
    procedure SearchChanged(Sender: TObject);
    procedure SearchNow(Sender: TObject);
    procedure ClearSearch(Sender: TObject);
    procedure SearchKey(Sender: TObject; var Key: Char);
    procedure ApplySearch(KeepID: Integer; AfterWrite: Boolean);
    procedure AddCatalogFilm(Sender: TObject);
    procedure DeleteCatalogFilm(Sender: TObject);
    procedure RunCard(Sender: TObject; Adding: Boolean);
    procedure ReloadLists(AllID, DetailID: Integer; const Action: string);
    procedure OpenCard(Sender: TObject);
    procedure UpdateFilmCount;
    procedure GenresAfterScroll(DataSet: TDataSet);
    procedure ClearInputs;
    procedure ShowItem(AItem: TCatalogItem);
    function ReadFilm: TFilm;
  end;

var
  frmMain: TfrmMain;

implementation

uses
  uData, uCatalogFrame, uFilmCard, uFilmService;

{$R *.dfm}

// При ошибке оставляем доступными учебные операции в памяти.
procedure TfrmMain.FormCreate(Sender: TObject);
var
  Path: string;
  Catalog: TCatalogFrame;
begin
  try
    Path := dmCinema.Connect;
    FDatabasePath := Path;
    dmCinema.OpenCatalog;
    FPhotoFolder := ExtractFileDir(ExtractFileDir(Path)) + '\Photo';
    Catalog := TCatalogFrame.Create(tabFilms);
    Catalog.OnOpenCard := OpenCard;
    Catalog.OnAddFilm := AddCatalogFilm;
    Catalog.OnDeleteFilm := DeleteCatalogFilm;
    Catalog.ShowFilms(tabFilms, dmCinema.dsFilms);
    CreateSearchBar;
    TCatalogFrame.Create(pnlGenres).ShowGenres(pnlGenres, dmCinema.dsGenres);
    Catalog := TCatalogFrame.Create(pnlGenreFilms);
    Catalog.OnOpenCard := OpenCard;
    Catalog.OnAddFilm := AddCatalogFilm;
    Catalog.OnDeleteFilm := DeleteCatalogFilm;
    Catalog.ShowFilms(pnlGenreFilms, dmCinema.dsGenreFilms);
    dmCinema.tblGenres.AfterScroll := GenresAfterScroll;
    chkAllFilmsClick(chkAllFilms);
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

// Ноль означает, что в текущей выборке нет записи.
function SelectedFilmID(Rows: TDataSet): Integer;
begin
  Result := 0;
  if Rows.Active and not Rows.IsEmpty then
    Result := Rows.FieldByName('id').AsInteger;
end;

// Панель относится только к вкладке полного каталога.
procedure TfrmMain.CreateSearchBar;
var
  Bar: TPanel;
  Btn: TButton;

  function Px(N: Integer): Integer;
  begin
    Result := (N * CurrentPPI + 48) div 96;
  end;

  procedure Place(C: TControl; X, Y, W, H: Integer);
  begin
    C.Parent := Bar;
    C.SetBounds(Px(X), Px(Y), Px(W), Px(H));
  end;

begin
  Bar := TPanel.Create(Self);
  Bar.Parent := tabFilms;
  Bar.Align := alTop;
  Bar.Height := Px(72);
  Bar.BevelOuter := bvNone;
  Bar.ParentBackground := False;
  Bar.Color := $00F7F5F3;

  FSearchField := TComboBox.Create(Self);
  Place(FSearchField, 12, 10, 122, 26);
  FSearchField.Style := csDropDownList;
  FSearchField.Items.Add('Название');
  FSearchField.Items.Add('Режиссёр');
  FSearchField.ItemIndex := 0;

  FSearchMode := TComboBox.Create(Self);
  Place(FSearchMode, 142, 10, 143, 26);
  FSearchMode.Style := csDropDownList;
  FSearchMode.Items.Add('Перейти');
  FSearchMode.Items.Add('Фильтровать');
  FSearchMode.ItemIndex := 0;

  FSearchText := TEdit.Create(Self);
  Place(FSearchText, 293, 10, 240, 26);
  FSearchText.MaxLength := 150;
  FSearchText.TextHint := 'Введите текст поиска';
  FSearchText.OnKeyPress := SearchKey;

  Btn := TButton.Create(Self);
  Place(Btn, 541, 8, 76, 29);
  Btn.Caption := 'Найти';
  Btn.OnClick := SearchNow;
  Btn := TButton.Create(Self);
  Place(Btn, 625, 8, 90, 29);
  Btn.Caption := 'Сбросить';
  Btn.OnClick := ClearSearch;

  FSearchInfo := TLabel.Create(Self);
  FSearchInfo.AutoSize := False;
  Place(FSearchInfo, 12, 42, 703, 24);
  FSearchTimer := TTimer.Create(Self);
  FSearchTimer.Enabled := False;
  FSearchTimer.Interval := 300;
  FSearchTimer.OnTimer := SearchNow;
  FSearchText.OnChange := SearchChanged;
  FSearchField.OnChange := SearchChanged;
  FSearchMode.OnChange := SearchChanged;
  ApplySearch(0, False);
end;

// Перезапуск таймера откладывает запрос до паузы во вводе.
procedure TfrmMain.SearchChanged(Sender: TObject);
begin
  FSearchTimer.Enabled := False;
  if (Trim(FSearchText.Text) = '') or (Sender <> FSearchText) then
    SearchNow(Sender)
  else
    FSearchTimer.Enabled := True;
end;

// Enter запускает поиск сразу, Escape восстанавливает каталог.
procedure TfrmMain.SearchKey(Sender: TObject; var Key: Char);
begin
  case Key of
    #13: begin Key := #0; SearchNow(Sender); end;
    #27: begin Key := #0; ClearSearch(Sender); end;
  end;
end;

// При очистке стараемся сохранить выделенный фильм.
procedure TfrmMain.ClearSearch(Sender: TObject);
begin
  if FSearchText.Text = '' then SearchNow(Sender)
  else FSearchText.Clear;
  if FSearchText.CanFocus then FSearchText.SetFocus;
end;

// Приводим таблицу к полному списку при сбое запроса.
procedure TfrmMain.SearchNow(Sender: TObject);
begin
  FSearchTimer.Enabled := False;
  try
    ApplySearch(SelectedFilmID(dmCinema.dsFilms.DataSet), False);
  except
    on E: Exception do
    begin
      dmCinema.ShowAllFilms;
      FSearchInfo.Caption := 'Показан весь каталог. Ошибка поиска: ' + E.Message;
      FSearchInfo.Hint := E.Message;
      FSearchInfo.ShowHint := True;
    end;
  end;
end;

// Locate оставляет весь список. LIKE меняет набор данных у общей сетки и навигатора.
procedure TfrmMain.ApplySearch(KeepID: Integer; AfterWrite: Boolean);
var
  FieldName, S: string;
  Rows: TDataSet;
begin
  FSearchTimer.Enabled := False;
  FSearchInfo.ShowHint := False;
  if FSearchField.ItemIndex = 1 then FieldName := 'director'
  else FieldName := 'title';
  S := Trim(FSearchText.Text);
  if (S <> '') and (FSearchMode.ItemIndex = 1) then
  begin
    dmCinema.FilterFilms(FieldName, S);
    Rows := dmCinema.dsFilms.DataSet;
    FSearchInfo.Caption := Format('Найдено: %d из %d   •   По любой части текста',
      [Rows.RecordCount, dmCinema.tblFilms.RecordCount]);
    if AfterWrite and (KeepID > 0) then
      if Rows.IsEmpty or not Rows.Locate('id', KeepID, []) then
        FSearchInfo.Caption := FSearchInfo.Caption + '   •   Запись вне отбора';
    Exit;
  end;
  dmCinema.ShowAllFilms;
  Rows := dmCinema.tblFilms;
  if (KeepID > 0) and not Rows.IsEmpty then Rows.Locate('id', KeepID, []);
  if S = '' then
  begin
    if FSearchMode.ItemIndex = 0 then
      FSearchInfo.Caption := 'По началу строки. Все фильмы остаются в таблице.'
    else FSearchInfo.Caption := 'По любой части текста. Пустая строка показывает весь каталог.';
  end
  else if AfterWrite then
    FSearchInfo.Caption := 'Список обновлён. Нажмите Enter для повторного поиска.'
  else if Rows.Locate(FieldName, S, [loCaseInsensitive, loPartialKey]) then
    FSearchInfo.Caption := 'Выделено первое совпадение по началу строки.'
  else FSearchInfo.Caption := 'Совпадений по началу строки нет. Попробуйте режим «Фильтровать».';
end;

// Обновляем обе таблицы, оставляя выбранный жанр без изменений.
procedure TfrmMain.ReloadLists(AllID, DetailID: Integer; const Action: string);
var
  Note: string;
begin
  try
    Note := Action;
    dmCinema.ShowAllFilms;
    dmCinema.tblFilms.Requery;
    if (AllID > 0) and not dmCinema.tblFilms.IsEmpty then
      dmCinema.tblFilms.Locate('id', AllID, []);
    dmCinema.OpenGenreFilms(chkAllFilms.Checked);
    if DetailID > 0 then
      if dmCinema.tblGenreFilms.IsEmpty or
        not dmCinema.tblGenreFilms.Locate('id', DetailID, []) then
        Note := Note + ' (вне отбора)';
    UpdateFilmCount;
    ApplySearch(AllID, True);
    sbDatabase.SimpleText := Format('%s  |  Фильмов: %d  |  Жанров: %d  |  %s',
      [Note, dmCinema.tblFilms.RecordCount, dmCinema.tblGenres.RecordCount,
       FDatabasePath]);
  except
    on E: Exception do
      MessageDlg(Action + '. Перезапустите программу для обновления списка.' +
        sLineBreak + E.Message, mtWarning, [mbOK], 0);
  end;
end;

// Запускаем добавление даже при отсутствии фильмов выбранного жанра.
procedure TfrmMain.AddCatalogFilm(Sender: TObject);
begin
  RunCard(Sender, True);
end;

// Двойной щелчок и кнопка изменения используют одну команду.
procedure TfrmMain.OpenCard(Sender: TObject);
begin
  RunCard(Sender, False);
end;

// Для новой записи на вкладке жанров заранее выбираем текущий жанр.
procedure TfrmMain.RunCard(Sender: TObject; Adding: Boolean);
var
  Rows: TDataSet;
  ID, GenreID, AllID, DetailID: Integer;
begin
  if FSearchTimer.Enabled and (pages.ActivePage = tabFilms) then
  begin
    SearchNow(Self);
    Exit;
  end;
  Rows := TCatalogFrame(Sender).gridRows.DataSource.DataSet;
  if not Rows.Active then Exit;
  AllID := SelectedFilmID(dmCinema.dsFilms.DataSet);
  DetailID := SelectedFilmID(dmCinema.tblGenreFilms);
  GenreID := 0;
  ID := 0;
  if Adding then
  begin
    if (Rows = dmCinema.tblGenreFilms) and not chkAllFilms.Checked
      and not dmCinema.tblGenres.IsEmpty then
      GenreID := dmCinema.tblGenres.FieldByName('id').AsInteger;
  end
  else
  begin
    ID := SelectedFilmID(Rows);
    if ID = 0 then Exit;
  end;
  try
    if not TfrmFilmCard.EditFilm(Self, ID, GenreID, FPhotoFolder) then Exit;
  except
    on E: Exception do
    begin
      MessageDlg('Ошибка карточки.' + sLineBreak + E.Message, mtError, [mbOK], 0);
      Exit;
    end;
  end;
  if Adding or (Rows = dmCinema.dsFilms.DataSet) then AllID := ID;
  if Rows = dmCinema.tblGenreFilms then DetailID := ID;
  ReloadLists(AllID, DetailID, Format('Фильм сохранён, код %d', [ID]));
end;

// Подтверждаем конкретное название и ID. По умолчанию выбрано «Нет».
procedure TfrmMain.DeleteCatalogFilm(Sender: TObject);
var
  Rows: TDataSet;
  ID, AllID, DetailID: Integer;
  Question: string;
begin
  if FSearchTimer.Enabled and (pages.ActivePage = tabFilms) then
  begin
    SearchNow(Self);
    Exit;
  end;
  Rows := TCatalogFrame(Sender).gridRows.DataSource.DataSet;
  ID := SelectedFilmID(Rows);
  if ID = 0 then Exit;
  Question := Format('Удалить фильм «%s» (%d г., код %d)?',
    [Rows.FieldByName('title').AsString, Rows.FieldByName('release_year').AsInteger,
     ID]) + sLineBreak + 'Восстановить запись из программы будет нельзя.';
  if MessageDlg(Question, mtConfirmation, [mbYes, mbNo], 0, mbNo) <> mrYes then Exit;
  AllID := SelectedFilmID(dmCinema.dsFilms.DataSet);
  DetailID := SelectedFilmID(dmCinema.tblGenreFilms);
  if AllID = ID then AllID := 0;
  if DetailID = ID then DetailID := 0;
  try
    TFilmService.DeleteFilm(dmCinema.conCinema, ID);
  except
    on E: Exception do
    begin
      MessageDlg('Ошибка удаления.' + sLineBreak + E.Message, mtError, [mbOK], 0);
      Exit;
    end;
  end;
  ReloadLists(AllID, DetailID, 'Фильм удалён');
end;

// Модуль данных создаётся раньше формы и переживает её.
procedure TfrmMain.FormDestroy(Sender: TObject);
begin
  if Assigned(FSearchTimer) then FSearchTimer.Enabled := False;
  if Assigned(dmCinema) then
  begin
    dmCinema.dsFilms.OnDataChange := nil;
    dmCinema.dsGenreFilms.OnDataChange := nil;
    dmCinema.tblGenres.AfterScroll := nil;
  end;
end;

// Считаем строки правой таблицы, включая случай пустого жанра.
procedure TfrmMain.UpdateFilmCount;
var
  GroupName: string;
begin
  if not dmCinema.tblGenreFilms.Active then
  begin
    lblFilmCount.Caption := 'Список недоступен';
    Exit;
  end;
  if chkAllFilms.Checked then
    GroupName := 'Весь каталог'
  else
    GroupName := dmCinema.tblGenres.FieldByName('genre_name').AsString;
  lblFilmCount.Caption := Format('%s   |   Записей: %d',
    [GroupName, dmCinema.tblGenreFilms.RecordCount]);
end;

// ADO перестраивает подчинённый набор при смене жанра.
procedure TfrmMain.GenresAfterScroll(DataSet: TDataSet);
begin
  UpdateFilmCount;
end;

// При ошибке оставляем доступ к независимому каталогу.
procedure TfrmMain.chkAllFilmsClick(Sender: TObject);
begin
  try
    dmCinema.OpenGenreFilms(chkAllFilms.Checked);
    UpdateFilmCount;
  except
    on E: Exception do
    begin
      lblFilmCount.Caption := 'Список недоступен';
      MessageDlg('Не удалось открыть фильмы по жанрам.' + sLineBreak +
        E.Message, mtError, [mbOK], 0);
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
