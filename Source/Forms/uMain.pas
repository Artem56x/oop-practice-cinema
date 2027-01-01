unit uMain;

interface

uses
  System.JSON, System.SysUtils, System.Classes, System.Types, Vcl.Controls, Vcl.Forms,
  uData, uCatalogFrame, Data.DB, Vcl.ExtCtrls, Vcl.ComCtrls, Vcl.Dialogs, Vcl.StdCtrls, Vcl.Menus, uClasses, uCinemaGlass;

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
    FGlass: TGlassView;
    FGlassMenu: TMenuItem;
    FDeskMenu: TMainMenu;
    FStartGlass: TTimer;
    FMainCatalog, FGenreCatalog: TCatalogFrame;
    FOnline: Boolean;
    FPhotoFolder, FDatabasePath: string;
    FSearchField: TComboBox;
    FFilterText: TCheckBox;
    FInvalidSelection: Boolean;
    FSearchText: TEdit;
    FSearchInfo: TLabel;
    FSearchTimer: TTimer;
    FExportMenu: TPopupMenu;
    FBar: TPanel;
    FOptions: TGroupBox;
    FToggle: TButton;
    FUse, FFavorites: TCheckBox;
    FGenre, FFormat, FPoster, FScore: TComboBox;
    FYearA, FYearB, FMinA, FMinB, FRateA, FRateB, FCountry, FAge: TEdit;
    FResetting: Boolean;
    procedure InstallGlass;
    procedure ToggleGlass(Sender: TObject);
    procedure SetAboutVisible(ShowItemInMenu: Boolean);
    procedure ClassicMode;
    procedure RefreshGenreDirectory;
    procedure GlassAction(const Command: string; ItemID: Integer);
    procedure HandleAppException(Sender: TObject; E: Exception);
{$IFDEF DEBUG}
    procedure InstallTestMenu;
    procedure TestLogClick(Sender: TObject);
{$ENDIF}
    function ActionRows(Catalog: TCatalogFrame; Adding: Boolean): TDataSet;
    procedure InitializeWorkspace;
    procedure ConfirmClose(Sender: TObject; var CanClose: Boolean);
    procedure MenuCommand(Sender: TObject);
    procedure ActivateTab(Tab: TTabSheet);
    procedure OpenNamedTab(const ACaption: string);
    procedure ArrangePractice(Sender: TObject);
    procedure CreateOptions;
    procedure ToggleOptions(Sender: TObject);
    procedure FilterChanged(Sender: TObject);
    procedure ResetOptions(Sender: TObject);
    procedure PageChanged(Sender: TObject);
    function ReadOptions: TFilmFilter;
    procedure CreateSearchBar;
    procedure CreateQuickTools;
    function CurrentFilms: TDataSet;
    procedure FilmReportClick(Sender: TObject);
    procedure FilmExportClick(Sender: TObject);
    procedure FilmExportFormatClick(Sender: TObject);
    procedure SearchChanged(Sender: TObject);
    procedure SearchNow(Sender: TObject);
    procedure ClearSearch(Sender: TObject);
    procedure SearchKey(Sender: TObject; var Key: Char);
    procedure DoSearch(KeepID: Integer; AfterWrite: Boolean);
    procedure AddCatalogFilm(Sender: TObject);
    procedure DeleteCatalogFilm(Sender: TObject);
    procedure RunCard(Sender: TObject; Adding: Boolean; InitialGenreID: Integer = 0);
    procedure ReloadLists(AllID, DetailID: Integer; const Action: string);
    procedure OpenCard(Sender: TObject);
    procedure UpdateFilmCount;
    procedure GenresAfterScroll(DataSet: TDataSet);
    procedure ClearInputs;
    procedure ShowItem(AItem: TCatalogItem);
    function GlassPractice(const Op: string; Args: TJSONObject): string;
    function ReadFilm: TFilm;
  end;

var
  frmMain: TfrmMain;

implementation

uses
  uCinemaDesk, uFilmCard, uFilmService, uQueriesFrame, uAnalyticsFrame, uReportService, uExportService,
{$IFDEF DEBUG}
  System.IOUtils,
{$ENDIF}
  Vcl.AppEvnts, uCinemaMenu, uAbout, Vcl.ImgList, Vcl.Graphics;

{$R *.dfm}

// Выбор источника данных до создания каталога.
function ConnectionChoice(const FileName, Reason: string): Integer;
var
  Dialog: TForm;
  Details: TMemo;

  function Px(N: Integer): Integer;
  begin
    Result := (N * Dialog.CurrentPPI + 48) div 96;
  end;

  procedure AddChoice(const CaptionText: string; X, W, Code: Integer);
  var
    B: TButton;
  begin
    B := TButton.Create(Dialog);
    B.Parent := Dialog;
    B.SetBounds(Px(X), Px(175), Px(W), Px(38));
    B.Caption := CaptionText;
    B.ModalResult := Code;
    B.Cancel := Code = mrCancel;
    B.Default := Code = mrRetry;
  end;

begin
  Dialog := TForm.CreateNew(nil);
  try
    Dialog.BorderStyle := bsDialog;
    Dialog.Position := poScreenCenter;
    Dialog.Caption := 'Cinema — не удалось открыть каталог';
    Dialog.ClientWidth := Px(540);
    Dialog.ClientHeight := Px(226);
    Details := TMemo.Create(Dialog);
    Details.Parent := Dialog;
    Details.SetBounds(Px(12), Px(12), Px(516), Px(150));
    Details.ReadOnly := True;
    Details.ScrollBars := ssVertical;
    Details.Text := FileName + sLineBreak + sLineBreak + Reason;
    AddChoice('Повторить', 12, 132, mrRetry);
    AddChoice('Выбрать базу…', 152, 156, mrYes);
    AddChoice('Работать в памяти', 316, 212, mrCancel);
    Result := Dialog.ShowModal;
  finally
    Dialog.Free;
  end;
end;

function OpenCinemaDatabase(out FileName: string): Boolean;
var
  Picker: TOpenDialog;
  Selected: Boolean;
  Reason: string;
begin
  Result := False;
  // Открытие второй базы из меню не меняет настройки основного окна.
  if (ParamCount = 2) and SameText(ParamStr(1), '--cinema-db') then
  begin
    FileName := ExpandFileName(ParamStr(2));
    dmCinema.Connect(FileName);
    Exit(True);
  end;
  Selected := False;
  try
    FileName := dmCinema.StartupPath;
  except
    on E: Exception do
    begin
      HideCinemaSplash;
      ShowMessage('Не удалось прочитать настройки. Проверю стандартный путь.' +
        sLineBreak + E.Message);
      FileName := dmCinema.DefaultPath;
    end;
  end;
  Picker := TOpenDialog.Create(nil);
  try
    Picker.Title := 'Выберите основную базу Cinema';
    Picker.Filter := 'Microsoft Access (*.accdb)|*.accdb';
    Picker.Options := [ofFileMustExist, ofPathMustExist, ofNoChangeDir, ofEnableSizing];
    Picker.InitialDir := ExtractFileDir(dmCinema.DefaultPath);
    repeat
      try
        dmCinema.Connect(FileName);
        Break;
      except
        on E: Exception do Reason := E.Message;
      end;
      HideCinemaSplash;
      case ConnectionChoice(FileName, Reason) of
        mrRetry: Continue;
        mrYes:
          begin
            if not Picker.Execute then Exit;
            FileName := ExpandFileName(Picker.FileName);
            Selected := True;
          end;
      else
        Exit;
      end;
    until False;
    Result := True;
    if Selected then
    begin
      try
        dmCinema.SavePath(FileName);
      except
        on E: Exception do
          ShowMessage('База открыта, но путь не сохранён.' + sLineBreak + E.Message);
      end;
    end;
  finally
    Picker.Free;
  end;
end;

// Пересчитываем доли от клиентской области вкладки при каждом изменении размера.
procedure TfrmMain.ArrangePractice(Sender: TObject);
var
  X, Gap, W, Col, BtnW, H: Integer;
  function Px(N: Integer): Integer;
  begin
    Result := (N * CurrentPPI + 48) div 96;
  end;

  procedure Pair(L: TLabel; E: TEdit; Index, Y: Integer);
  begin
    L.Left := X + Index * (Col + Gap);
    L.Top := Px(Y);
    E.SetBounds(L.Left, Px(Y + 24), Col, Px(25));
  end;

  procedure ActionButton(B: TButton; Index: Integer);
  begin
    B.SetBounds(X + Index * (BtnW + Gap), Px(176), BtnW, Px(38));
  end;

begin
  if csDestroying in ComponentState then Exit;
  X := Px(18);
  Gap := Px(12);
  W := tabPractice.ClientWidth - X * 2;
  if W < Px(400) then Exit;
  Col := (W - 2 * Gap) div 3;
  BtnW := (W - 3 * Gap) div 4;
  Pair(lblTitle, edtTitle, 0, 18);
  Pair(lblDirector, edtDirector, 1, 18);
  Pair(lblReleaseYear, edtReleaseYear, 2, 18);
  Pair(lblDuration, edtDuration, 0, 94);
  Pair(lblRating, edtRating, 1, 94);
  ActionButton(btnAddFilm, 0);
  ActionButton(btnLoadExamples, 1);
  ActionButton(btnClear, 2);
  ActionButton(btnAddGenre, 3);
  lblFilms.Left := X;
  lblFilms.Top := Px(228);
  H := tabPractice.ClientHeight - Px(268);
  if H < Px(54) then H := Px(54);
  memFilms.SetBounds(X, Px(252), W, H);
end;

// При ошибке оставляем доступными учебные операции в памяти.
function SelectedFilmID(Rows: TDataSet): Integer; forward;

procedure TfrmMain.FormCreate(Sender: TObject);
var
  Events: TApplicationEvents;
begin
  Events := TApplicationEvents.Create(Self);
  Events.OnException := HandleAppException;
  Caption := CinemaTitle;
  OnCloseQuery := ConfirmClose;
  InitializeWorkspace;
  InstallCinemaMenu(Self, FOnline, MenuCommand);
{$IFDEF DEBUG}
  InstallTestMenu;
{$ENDIF}
  
    if FOnline then
  begin
    CinemaWorkspace(pages, FBar, FMainCatalog.pnlTools, FMainCatalog.gridRows,
      FSearchText, FSearchField, FFilterText, FSearchInfo, FOptions, FToggle);
    InstallGlass;
  end;
  CinemaModeMenu(Self, pages, FGlassMenu);
end;

procedure TfrmMain.InstallGlass;
begin
  FDeskMenu := Self.Menu;
  FGlassMenu := TMenuItem.Create(Self.Menu);
  FGlassMenu.Caption := 'Кинотеатр';
  FGlassMenu.OnClick := ToggleGlass;
  Self.Menu.Items.Add(FGlassMenu);
  if FindCmdLineSwitch('classic', True) then Exit;
  FStartGlass := TTimer.Create(Self);
  FStartGlass.Enabled := False;
  FStartGlass.Interval := 100;
  FStartGlass.OnTimer := ToggleGlass;
  FStartGlass.Enabled := True;
end;

procedure TfrmMain.SetAboutVisible(ShowItemInMenu: Boolean);
var
  I, J: Integer;
  Section, Entry: TMenuItem;
begin
  if not Assigned(Self.Menu) then Exit;
  for I := 0 to Self.Menu.Items.Count - 1 do
  begin
    Section := Self.Menu.Items[I];
    for J := 0 to Section.Count - 1 do
    begin
      Entry := Section.Items[J];
      if Entry.Tag <> Ord(cmAbout) then Continue;
      Entry.Visible := ShowItemInMenu;
      if Section.Count = 1 then Section.Visible := ShowItemInMenu;
      Exit;
    end;
  end;
end;

procedure TfrmMain.ClassicMode;
begin
  if Assigned(FDeskMenu) then Self.Menu := FDeskMenu;
  SetAboutVisible(True);
  if Assigned(FGlass) then FGlass.Pause;
  sbDatabase.Visible := True;
  CinemaDeskVisible(pages, True);
  if Assigned(FGlassMenu) then FGlassMenu.Caption := 'Кинотеатр';
end;

procedure TfrmMain.ToggleGlass(Sender: TObject);
var
  Rows: TDataSet;
begin
  if Assigned(FStartGlass) then FStartGlass.Enabled := False;
  if not FOnline or (csDestroying in ComponentState) then Exit;
  if Assigned(FGlass) and FGlass.Visible then
  begin
    ClassicMode;
    Exit;
  end;
  try
    Rows := CurrentFilms;
    if not Rows.Active then Exit;
    CinemaDeskVisible(pages, False);
    sbDatabase.Visible := False;
    SetAboutVisible(False);
    Self.Menu := nil;
    if not Assigned(FGlass) then
    begin
      FGlass := TGlassView.Create(Self);
      FGlass.Parent := Self;
      FGlass.BringToFront;
      FGlass.PracticeHandler := GlassPractice;
      FGlass.StudyPath := ExtractFilePath(FDatabasePath) + 'study.accdb';
      FGlass.Start(FPhotoFolder, CurrentFilms, GlassAction);
    end
    else FGlass.Resume;
  except
    on E: Exception do
    begin
      ClassicMode;
      FreeAndNil(FGlass);
      MessageDlg('Открыт табличный режим.' + sLineBreak + E.Message,
        mtWarning, [mbOK], 0);
    end;
  end;
end;

// Карточка и удаление используют действующие проверки Delphi и выбранный ключ.
// Оба режима используют одни и те же справочник, фильтр и каталог.
procedure TfrmMain.RefreshGenreDirectory;
var
  OldGenre, OldFilter, AllID, DetailID, I: Integer;
begin
  OldGenre := SelectedFilmID(dmCinema.tblGenres);
  AllID := SelectedFilmID(dmCinema.dsFilms.DataSet);
  DetailID := SelectedFilmID(dmCinema.tblGenreFilms);
  OldFilter := 0;
  if FGenre.ItemIndex > 0 then
    OldFilter := Integer(NativeInt(FGenre.Items.Objects[FGenre.ItemIndex]));
  FSearchTimer.Enabled := False;
  FResetting := True;
  try
    dmCinema.ShowAllFilms;
    dmCinema.OpenCatalog;
    if (OldGenre > 0) and not dmCinema.tblGenres.IsEmpty then
      dmCinema.tblGenres.Locate('id', OldGenre, []);
    FGenre.Items.BeginUpdate;
    try
      FGenre.Items.Clear;
      FGenre.Items.Add('Все жанры');
      dmCinema.GenreChoices(FGenre.Items);
      I := 0;
      if OldFilter > 0 then
        I := FGenre.Items.IndexOfObject(TObject(NativeInt(OldFilter)));
      if I < 0 then I := 0;
      FGenre.ItemIndex := I;
    finally
      FGenre.Items.EndUpdate;
    end;
  finally
    FResetting := False;
  end;
  ReloadLists(AllID, DetailID, 'Справочник жанров обновлён');
end;

procedure TfrmMain.GlassAction(const Command: string; ItemID: Integer);
var
  Rows: TDataSet;
begin
  if Command = 'classic' then
  begin
    ClassicMode;
    ActivateTab(tabFilms);
  end
  else if Command = 'about' then TfrmAbout.OpenDialog(Self)
  else if Command = 'reset' then ResetOptions(Self)
  else if Command = 'genresChanged' then RefreshGenreDirectory
  else if Command = 'glassSaved' then
    ReloadLists(ItemID, SelectedFilmID(dmCinema.tblGenreFilms),
      Format('Фильм сохранён, код %d', [ItemID]))
  else if Command = 'add' then AddCatalogFilm(FMainCatalog)
  else if Command = 'addInGenre' then RunCard(FMainCatalog, True, ItemID)
  else if (Command = 'edit') or (Command = 'delete') then
  begin
    Rows := CurrentFilms;
    if Rows.IsEmpty or not Rows.Locate('id', ItemID, []) then
      raise Exception.Create('Фильм отсутствует в текущей выборке.');
    if SelectedFilmID(Rows) <> ItemID then
      raise Exception.Create('Не удалось выбрать указанный фильм.');
    if Command = 'edit' then OpenCard(FMainCatalog)
    else DeleteCatalogFilm(FMainCatalog);
  end;
end;

// Локальные проверки ввода остаются в своих обработчиках.
// Сюда приходят исключения, дошедшие до цикла сообщений VCL.
procedure TfrmMain.HandleAppException(Sender: TObject; E: Exception);
var
  Msg: string;
{$IFDEF DEBUG}
  LogPath, Entry: string;
{$ENDIF}
begin
  Msg := 'Не удалось выполнить действие.' + sLineBreak + E.Message;
{$IFDEF DEBUG}
  try
    LogPath := ExtractFilePath(ParamStr(0)) + 'errors.log';
    Entry := StringReplace(E.Message, #13, ' ', [rfReplaceAll]);
    Entry := StringReplace(Entry, #10, ' ', [rfReplaceAll]);
    Entry := FormatDateTime('yyyy-mm-dd hh:nn:ss.zzz', Now) +
      '  ' + E.ClassName + ': ' + Entry + sLineBreak;
    TFile.AppendAllText(LogPath, Entry, TEncoding.UTF8);
    Msg := Msg + sLineBreak + sLineBreak + 'Журнал: ' + LogPath;
  except
    on LogError: Exception do
      Msg := Msg + sLineBreak + 'Не удалось записать журнал. ' + LogError.Message;
  end;
{$ENDIF}
  MessageDlg(Msg, mtError, [mbOK], 0);
end;

{$IFDEF DEBUG}
// Команда для занятия 1.22. В рабочей сборке меню и искусственной ошибки нет.
procedure TfrmMain.InstallTestMenu;
var
  Section, Item: TMenuItem;
begin
  Section := TMenuItem.Create(Self.Menu);
  Section.Caption := 'Тест';
  Self.Menu.Items.Add(Section);
  Item := TMenuItem.Create(Self.Menu);
  Item.Caption := 'Проверить журнал';
  Item.OnClick := TestLogClick;
  Section.Add(Item);
end;

procedure TfrmMain.TestLogClick(Sender: TObject);
begin
  // Не перехватываем исключение здесь, чтобы проверить настоящий OnException.
  raise Exception.Create('Учебная проверка журнала Cinema 1.22.');
end;
{$ENDIF}

procedure TfrmMain.ConfirmClose(Sender: TObject; var CanClose: Boolean);
var
  D: TForm;
  Msg: string;
begin
  CanClose := False;
  Msg := 'Закрыть это окно Cinema?';
  if Trim(memFilms.Text) <> '' then
    Msg := Msg + sLineBreak +
      'Записи на вкладке «Практика ООП» будут потеряны.';
  D := CreateMessageDialog(Msg, mtConfirmation, [mbYes, mbNo], mbNo,
    ['Да', 'Нет']);
  try
    D.Caption := 'Подтверждение выхода';
    D.Position := poMainFormCenter;
    CanClose := D.ShowModal = mrYes;
  finally
    D.Free;
  end;
end;

procedure TfrmMain.InitializeWorkspace;
var
  Path: string;
  Catalog: TCatalogFrame;
begin
  OnResize := ArrangePractice;
  ArrangePractice(nil);
  if Height > Monitor.WorkareaRect.Bottom - Monitor.WorkareaRect.Top then
    Height := Monitor.WorkareaRect.Bottom - Monitor.WorkareaRect.Top;
  if Width > Monitor.WorkareaRect.Right - Monitor.WorkareaRect.Left then
    Width := Monitor.WorkareaRect.Right - Monitor.WorkareaRect.Left;
  try
    if not OpenCinemaDatabase(Path) then
    begin
      pages.ActivePage := tabPractice;
      ArrangePractice(nil);
      tabFilms.TabVisible := False;
      tabGenres.TabVisible := False;
      sbDatabase.SimpleText := 'Работа в памяти. Выберите «Файл → Открыть базу в новом окне».';
      Exit;
    end;
    FDatabasePath := Path;
    if (ParamCount = 2) and SameText(ParamStr(1), '--cinema-db') then
      Caption := CinemaTitle + ' — ' + ExtractFileName(Path);
    FPhotoFolder := ExtractFileDir(Path);
    if SameText(ExtractFileName(FPhotoFolder), 'DB') then
      FPhotoFolder := ExtractFileDir(FPhotoFolder);
    FPhotoFolder := IncludeTrailingPathDelimiter(FPhotoFolder) + 'Photo';
    Catalog := TCatalogFrame.Create(tabFilms);
    Catalog.OnOpenCard := OpenCard;
    Catalog.OnAddFilm := AddCatalogFilm;
    Catalog.OnDeleteFilm := DeleteCatalogFilm;
    dmCinema.dsFilms.DataSet := nil;
    FMainCatalog := Catalog;
    Catalog.EnablePosters(FPhotoFolder);
    Catalog.ShowFilms(tabFilms, dmCinema.dsFilms, True);
    CreateSearchBar;
    TCatalogFrame.Create(pnlGenres).ShowGenres(pnlGenres, dmCinema.dsGenres);
    Catalog := TCatalogFrame.Create(pnlGenreFilms);
    FGenreCatalog := Catalog;
    Catalog.OnOpenCard := OpenCard;
    Catalog.OnAddFilm := AddCatalogFilm;
    Catalog.OnDeleteFilm := DeleteCatalogFilm;
    Catalog.ShowFilms(pnlGenreFilms, dmCinema.dsGenreFilms);
    dmCinema.tblGenres.AfterScroll := GenresAfterScroll;
    chkAllFilmsClick(chkAllFilms);
    TQueriesTab.Attach(pages, dmCinema.conCinema, Path);
    TAnalyticsFrame.Attach(pages, dmCinema.conCinema, CurrentFilms);
    sbDatabase.SimpleText := Format(
      'База данных подключена — %s    |    Фильмов: %d    |    Жанров: %d',
      [Path, dmCinema.tblFilms.RecordCount, dmCinema.tblGenres.RecordCount]);
    FOnline := True;
  except
    on E: Exception do
    begin
      pages.ActivePage := tabPractice;
      ArrangePractice(nil);
      tabFilms.TabVisible := False;
      tabGenres.TabVisible := False;
      HideCinemaSplash;
      sbDatabase.SimpleText := 'Каталог недоступен. Работа в памяти.';
      MessageDlg(E.Message, mtError, [mbOK], 0);
    end;
  end;
end;

// Ноль означает, что в текущей выборке нет записи.
function SelectedFilmID(Rows: TDataSet): Integer;
begin
  Result := 0;
  if Assigned(Rows) and Rows.Active and not Rows.IsEmpty then
    Result := Rows.FieldByName('id').AsInteger;
end;

procedure TfrmMain.ActivateTab(Tab: TTabSheet);
begin
  if pages.ActivePage = Tab then Exit;
  pages.ActivePage := Tab;
  // Программный переход должен выполнять те же действия, что и щелчок.
  if Assigned(pages.OnChange) then pages.OnChange(pages) else PageChanged(pages);
end;

procedure TfrmMain.OpenNamedTab(const ACaption: string);
var
  I: Integer;
begin
  for I := 0 to pages.PageCount - 1 do
    if SameText(pages.Pages[I].Caption, ACaption) then
    begin
      ActivateTab(pages.Pages[I]);
      Exit;
    end;
  ShowMessage('Вкладка «' + ACaption + '» недоступна.');
end;

procedure TfrmMain.MenuCommand(Sender: TObject);
var
  Action: TCinemaAction;
  Catalog: TCatalogFrame;
begin
  Action := TCinemaAction(TComponent(Sender).Tag);
  if Assigned(FGlass) and FGlass.Visible then
  begin
    case Action of
      cmReport: begin FGlass.RunOutput('report'); Exit; end;
      cmExcel: begin FGlass.RunOutput('xlsx'); Exit; end;
      cmCSV: begin FGlass.RunOutput('csv'); Exit; end;
      cmTXT: begin FGlass.RunOutput('txt'); Exit; end;
      cmAdd: begin FGlass.RunOutput('add'); Exit; end;
      cmDelete, cmCard:
        begin
          ShowMessage('Откройте нужный постер и выберите действие в карточке фильма.');
          Exit;
        end;
    end;
    if not (Action in [cmAbout, cmExit, cmOpenDB]) then ClassicMode;
  end;
  case Action of
    cmExit: Close;
    cmAbout: TfrmAbout.OpenDialog(Self);
    cmPractice: ActivateTab(tabPractice);
    cmOpenDB:
      try
        if FOnline then OpenDatabaseWindow(Self, FDatabasePath)
        else OpenDatabaseWindow(Self, '');
      except
        on E: Exception do MessageDlg(E.Message, mtError, [mbOK], 0);
      end;
  else
    if not FOnline then Exit;
    case Action of
      cmFilms: ActivateTab(tabFilms);
      cmGenres: ActivateTab(tabGenres);
      cmQueries: OpenNamedTab('Запросы');
      cmAnalytics: OpenNamedTab('Аналитика');
      cmAdd, cmCard, cmDelete:
        begin
          if pages.ActivePage = tabGenres then
            Catalog := FGenreCatalog
          else
          begin
            ActivateTab(tabFilms);
            Catalog := FMainCatalog;
          end;
          // Обработчики каталога ожидают фрейм, а не пункт меню.
          case Action of
            cmAdd: AddCatalogFilm(Catalog);
            cmCard: OpenCard(Catalog);
            cmDelete: DeleteCatalogFilm(Catalog);
          end;
        end;
      cmSearch, cmFilters, cmReset:
        begin
          ActivateTab(tabFilms);
          case Action of
            cmSearch:
              begin
                if FSearchText.CanFocus then FSearchText.SetFocus;
                FSearchText.SelectAll;
              end;
            cmFilters:
              begin
                if not FOptions.Visible then ToggleOptions(Self);
                if FUse.CanFocus then FUse.SetFocus;
              end;
            cmReset: ResetOptions(Self);
          end;
        end;
      cmReport: FilmReportClick(Self);
      // Используем действующие пункты экспорта с их исходными Tag.
      cmExcel: FExportMenu.Items[0].Click;
      cmCSV: FExportMenu.Items[1].Click;
      cmTXT: FExportMenu.Items[2].Click;
    end;
  end;
end;

// Даже если пользователь перешёл в аналитику до срабатывания таймера,
// сначала завершаем ввод. Ошибка не должна выдавать прошлые данные за новые.
function TfrmMain.CurrentFilms: TDataSet;
begin
  if FSearchTimer.Enabled then SearchNow(Self);
  if FInvalidSelection then
    raise Exception.Create('На вкладке «Фильмы» исправьте условия или нажмите «Сбросить».');
  Result := dmCinema.dsFilms.DataSet;
  if not Assigned(Result) or not Result.Active then
    raise Exception.Create('Каталог недоступен.');
end;

// Отчёт всегда использует текущую выборку основной таблицы фильмов.
procedure TfrmMain.FilmReportClick(Sender: TObject);
var
  Folder: string;
begin
  try
    Folder := IncludeTrailingPathDelimiter(
      ExtractFileDir(ExtractFileDir(dmCinema.DefaultPath))) + 'Report';
    TReportService.ShowCatalog(CurrentFilms, Folder);
  except
    on E: Exception do
      MessageDlg('Не удалось сформировать отчёт.' + sLineBreak + E.Message,
        mtError, [mbOK], 0);
  end;
end;

procedure TfrmMain.FilmExportClick(Sender: TObject);
var
  P: TPoint;
begin
  P := TControl(Sender).ClientToScreen(Point(0, TControl(Sender).Height));
  FExportMenu.Popup(P.X, P.Y);
end;

procedure TfrmMain.FilmExportFormatClick(Sender: TObject);
var
  Folder: string;
begin
  try
    Folder := IncludeTrailingPathDelimiter(
      ExtractFileDir(ExtractFileDir(dmCinema.DefaultPath))) + 'Report';
    TExportService.ExportCatalog(CurrentFilms, Folder,
      TExportFormat(TMenuItem(Sender).Tag));
  except
    on E: Exception do
      MessageDlg('Не удалось выполнить экспорт.' + sLineBreak + E.Message,
        mtError, [mbOK], 0);
  end;
end;

// Одинаковые команды меню и панели проходят через MenuCommand.
procedure TfrmMain.CreateQuickTools;
var
  Tools: TToolBar;
  Images: TImageList;
  IconBmp: TBitmap;

  function Px(N: Integer): Integer;
  begin
    Result := (N * CurrentPPI + 48) div 96;
  end;

  procedure Stroke(X1, Y1, X2, Y2: Integer);
  begin
    IconBmp.Canvas.MoveTo(Px(X1), Px(Y1));
    IconBmp.Canvas.LineTo(Px(X2), Px(Y2));
  end;

  procedure Tool(Action: TCinemaAction; const Tip: string; Ink: TColor);
  var
    Button: TToolButton;
    ImageNo: Integer;
  begin
    with IconBmp.Canvas do
    begin
      Brush.Color := clFuchsia;
      FillRect(Rect(0, 0, IconBmp.Width, IconBmp.Height));
      Pen.Color := Ink;
      Pen.Width := Px(2);
      case Action of
        cmAdd:
          begin
            Stroke(9, 2, 9, 16);
            Stroke(2, 9, 16, 9);
          end;
        cmDelete:
          begin
            Stroke(2, 5, 16, 5);
            Stroke(7, 2, 11, 2);
            Stroke(5, 7, 6, 15);
            Stroke(6, 15, 12, 15);
            Stroke(12, 15, 13, 7);
            Stroke(9, 8, 9, 13);
          end;
        cmReport:
          begin
            Rectangle(Px(3), Px(2), Px(16), Px(17));
            Stroke(6, 6, 13, 6);
            Stroke(6, 9, 13, 9);
            Stroke(6, 12, 11, 12);
          end;
        cmExcel:
          begin
            Rectangle(Px(2), Px(2), Px(17), Px(17));
            Stroke(6, 5, 12, 13);
            Stroke(6, 13, 12, 5);
          end;
      end;
    end;
    ImageNo := Images.AddMasked(IconBmp, clFuchsia);
    Button := TToolButton.Create(Tools);
    Button.Left := Tools.ButtonCount * Px(31);
    Button.ImageIndex := ImageNo;
    Button.Tag := Ord(Action);
    Button.Hint := Tip;
    Button.ShowHint := True;
    Button.OnClick := MenuCommand;
    Button.Parent := Tools;
  end;

begin
  Tools := TToolBar.Create(Self);
  Tools.Align := alNone;
  Tools.AutoSize := False;
  Tools.Parent := FBar;
  Tools.EdgeBorders := [];
  Tools.Flat := True;
  Tools.Wrapable := False;
  Tools.SetBounds(Px(142), Px(38), Px(130), Px(31));
  Images := TImageList.Create(Tools);
  Images.Width := Px(18);
  Images.Height := Px(18);
  Tools.Images := Images;
  IconBmp := TBitmap.Create;
  try
    IconBmp.SetSize(Images.Width, Images.Height);
    Tool(cmAdd, 'Добавить фильм', $00864B09);
    Tool(cmDelete, 'Удалить выбранный фильм', $003937BD);
    Tool(cmReport, 'Отчёт по выборке', $00AF562A);
    Tool(cmExcel, 'Экспорт выборки в Excel', $00467D14);
  finally
    IconBmp.Free;
  end;
  Tools.ButtonWidth := Px(30);
  Tools.ButtonHeight := Px(27);
end;

procedure TfrmMain.CreateSearchBar;
var
  Bar: TPanel;
  Btn: TButton;
  Item: TMenuItem;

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
  FBar := Bar;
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

  FFilterText := TCheckBox.Create(Self);
  Place(FFilterText, 142, 10, 143, 26);
  FFilterText.Caption := 'Фильтровать';
  FFilterText.Hint := 'Включено — оставить совпадения. Выключено — перейти к фильму.';
  FFilterText.ShowHint := True;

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
  Btn.OnClick := ResetOptions;
  CreateQuickTools;

  FExportMenu := TPopupMenu.Create(Self);
  Item := TMenuItem.Create(FExportMenu);
  Item.Caption := 'Excel (.xlsx)';
  Item.Tag := Ord(efExcel);
  Item.OnClick := FilmExportFormatClick;
  FExportMenu.Items.Add(Item);
  Item := TMenuItem.Create(FExportMenu);
  Item.Caption := 'CSV (.csv)';
  Item.Tag := Ord(efCSV);
  Item.OnClick := FilmExportFormatClick;
  FExportMenu.Items.Add(Item);
  Item := TMenuItem.Create(FExportMenu);
  Item.Caption := 'Текст (.txt)';
  Item.Tag := Ord(efText);
  Item.OnClick := FilmExportFormatClick;
  FExportMenu.Items.Add(Item);
  Btn := TButton.Create(Self);
  Place(Btn, 276, 39, 98, 27);
  Btn.Caption := 'Экспорт';
  Btn.OnClick := FilmExportClick;

  FSearchInfo := TLabel.Create(Self);
  FSearchInfo.AutoSize := False;
  FSearchInfo.EllipsisPosition := epEndEllipsis;
  Place(FSearchInfo, 382, 44, 336, 22);
  if FBar.ClientWidth > Px(722) then
    FSearchInfo.Width := FBar.ClientWidth - FSearchInfo.Left - Px(8);
  FSearchInfo.Anchors := [akLeft, akRight, akTop];
  FSearchTimer := TTimer.Create(Self);
  FSearchTimer.Enabled := False;
  FSearchTimer.Interval := 300;
  FSearchTimer.OnTimer := SearchNow;
  FSearchText.OnChange := SearchChanged;
  FSearchField.OnChange := SearchChanged;
  FFilterText.OnClick := SearchChanged;
  CreateOptions;
  pages.OnChange := PageChanged;
  DoSearch(0, False);
end;

// Условия на отдельной строке панели не меняют структуру формы в DFM.
procedure TfrmMain.CreateOptions;
var
  ResetButton: TButton;

  function Px(N: Integer): Integer;
  begin
    Result := (N * CurrentPPI + 48) div 96;
  end;

  procedure Place(C: TControl; X, Y, W: Integer);
  begin
    C.Parent := FOptions;
    C.SetBounds(Px(X), Px(Y), Px(W), Px(25));
  end;

  procedure LabelAt(const S: string; X, Y: Integer);
  var L: TLabel;
  begin
    L := TLabel.Create(Self);
    Place(L, X, Y, 100);
    L.Caption := S;
  end;

  function Combo(X, Y, W: Integer; const Values: array of string): TComboBox;
  var S: string;
  begin
    Result := TComboBox.Create(Self);
    Place(Result, X, Y, W);
    Result.Style := csDropDownList;
    for S in Values do Result.Items.Add(S);
    Result.ItemIndex := 0;
    Result.OnChange := FilterChanged;
  end;

  function Input(X, Y, W: Integer; const HintText: string): TEdit;
  begin
    Result := TEdit.Create(Self);
    Place(Result, X, Y, W);
    Result.TextHint := HintText;
    Result.MaxLength := 10;
    Result.OnChange := FilterChanged;
    Result.OnKeyPress := SearchKey;
  end;

begin
  FResetting := True;
  FToggle := TButton.Create(Self);
  FToggle.Parent := FBar;
  FToggle.SetBounds(Px(12), Px(39), Px(122), Px(27));
  FToggle.Caption := 'Фильтры';
  FToggle.OnClick := ToggleOptions;
  FOptions := TGroupBox.Create(Self);
  FOptions.Visible := False;
  FOptions.Parent := FBar;
  FOptions.SetBounds(Px(10), Px(70), Px(709), Px(160));
  FOptions.Caption := ' Условия отбора ';

  FUse := TCheckBox.Create(Self);
  Place(FUse, 10, 17, 175);
  FUse.Caption := 'Включить фильтры';
  FUse.OnClick := FilterChanged;
  FFavorites := TCheckBox.Create(Self);
  Place(FFavorites, 200, 17, 180);
  FFavorites.Caption := 'Только избранное';
  FFavorites.OnClick := FilterChanged;
  LabelAt('Жанр', 10, 46);
  FGenre := Combo(10, 64, 155, ['Все жанры']);
  dmCinema.GenreChoices(FGenre.Items);
  LabelAt('Год выпуска', 176, 46);
  FYearA := Input(176, 64, 64, 'от');
  FYearB := Input(245, 64, 64, 'до');
  LabelAt('Рейтинг', 320, 46);
  FRateA := Input(320, 64, 54, 'от');
  FRateB := Input(379, 64, 54, 'до');
  LabelAt('Минуты', 444, 46);
  FMinA := Input(444, 64, 62, 'от');
  FMinB := Input(511, 64, 62, 'до');
  LabelAt('Формат', 584, 46);
  FFormat := Combo(584, 64, 112, ['Любой', '2D', '3D']);

  LabelAt('Страна', 10, 98);
  FCountry := Input(10, 116, 155, 'Часть названия');
  FCountry.MaxLength := 100;
  LabelAt('Возраст', 176, 98);
  FAge := Input(176, 116, 85, '12+');
  LabelAt('Постер', 272, 98);
  FPoster := Combo(272, 116, 141, ['Любой', 'С постером', 'Без постера']);
  LabelAt('Оценка', 424, 98);
  FScore := Combo(424, 116, 135, ['Любая', 'С оценкой', 'Без оценки']);
  ResetButton := TButton.Create(Self);
  Place(ResetButton, 570, 114, 126);
  ResetButton.Caption := 'Сбросить всё';
  ResetButton.OnClick := ResetOptions;
  FResetting := False;
end;

// Раскрытие и сворачивание не меняют текущую выборку.
procedure TfrmMain.ToggleOptions(Sender: TObject);
begin
  FOptions.Visible := not FOptions.Visible;
  if FOptions.Visible then FBar.Height := FOptions.Top + FOptions.Height + 6
  else FBar.Height := FOptions.Top + 2;
end;

// При вводе в числовые поля ждём паузу, чтобы не мешать набору.
procedure TfrmMain.FilterChanged(Sender: TObject);
begin
  if FResetting then Exit;
  FRateA.Enabled := FScore.ItemIndex <> 2;
  FRateB.Enabled := FRateA.Enabled;
  FSearchTimer.Enabled := False;
  if (Sender is TEdit) and FUse.Checked then FSearchTimer.Enabled := True
  else SearchNow(Sender);
end;

// Общий сброс возвращает полный каталог даже при пустом результате.
procedure TfrmMain.ResetOptions(Sender: TObject);
var I: Integer;
begin
  FResetting := True;
  try
    FSearchTimer.Enabled := False;
    FSearchText.Clear;
    FFilterText.Checked := False;
    for I := 0 to FOptions.ControlCount - 1 do
    begin
      if FOptions.Controls[I] is TComboBox then
        TComboBox(FOptions.Controls[I]).ItemIndex := 0
      else if FOptions.Controls[I] is TEdit then
        TEdit(FOptions.Controls[I]).Clear
      else if FOptions.Controls[I] is TCheckBox then
        TCheckBox(FOptions.Controls[I]).Checked := False;
    end;
    FRateA.Enabled := True;
    FRateB.Enabled := True;
  finally
    FResetting := False;
  end;
  SearchNow(Sender);
end;

// Смена вкладки не сбрасывает выборку и порядок строк.
procedure TfrmMain.PageChanged(Sender: TObject);
begin
  if pages.ActivePage = tabPractice then ArrangePractice(nil);
  if not FOnline then Exit;
  if (pages.ActivePage <> tabFilms) and FSearchTimer.Enabled then SearchNow(Self);
end;

// Строим только проверенные условия. Пустые границы не ограничивают выборку.
function TfrmMain.ReadOptions: TFilmFilter;
var
  Expr, Age: string;
  G: Integer;

  procedure Add(const Clause: string);
  begin
    if Expr <> '' then Expr := Expr + ' AND ';
    Expr := Expr + Clause;
  end;

  procedure IntRange(A, B: TEdit; const Field, ALabel: string);
  var L, H: Integer;
  begin
    L := 0;
    H := MaxInt;
    if Trim(A.Text) <> '' then
    begin
      if not TryStrToInt(Trim(A.Text), L) or (L < 1) then
        raise EConvertError.Create(ALabel + ' — введите целое число больше нуля.');
      Add(Field + ' >= ' + IntToStr(L));
    end;
    if Trim(B.Text) <> '' then
    begin
      if not TryStrToInt(Trim(B.Text), H) or (H < 1) then
        raise EConvertError.Create(ALabel + ' — введите целое число больше нуля.');
      Add(Field + ' <= ' + IntToStr(H));
    end;
    if L > H then raise EConvertError.Create(ALabel + ' — нижняя граница выше верхней.');
  end;

  function Rating(E: TEdit): Double;
  var V: string; Settings: TFormatSettings;
  begin
    V := Trim(E.Text);
    if V = '' then Exit(-1);
    Settings := TFormatSettings.Create;
    Settings.DecimalSeparator := '.';
    V := StringReplace(V, ',', '.', [rfReplaceAll]);
    if not TryStrToFloat(V, Result, Settings) or not ((Result >= 0) and (Result <= 10)) then
      raise EConvertError.Create('Рейтинг должен быть от 0 до 10.');
  end;

begin
  Result := Default(TFilmFilter);
  Result.MinRating := -1;
  Result.MaxRating := -1;
  if not FUse.Checked then Exit;
  Expr := '';
  if FGenre.ItemIndex > 0 then
  begin
    G := Integer(NativeInt(FGenre.Items.Objects[FGenre.ItemIndex]));
    Add('genre_id = ' + IntToStr(G));
  end;
  IntRange(FYearA, FYearB, 'release_year', 'Год');
  IntRange(FMinA, FMinB, 'duration_min', 'Минуты');
  if FFormat.ItemIndex > 0 then Add('film_format = ' + QuotedStr(FFormat.Text));
  Age := Trim(FAge.Text);
  if Age <> '' then Add('age_category = ' + QuotedStr(Age));
  Result.LocalExpr := Expr;
  Result.Country := Trim(FCountry.Text);
  Result.Favorites := FFavorites.Checked;
  Result.PosterMode := FPoster.ItemIndex;
  Result.RatingMode := FScore.ItemIndex;
  if Result.RatingMode <> 2 then
  begin
    Result.MinRating := Rating(FRateA);
    Result.MaxRating := Rating(FRateB);
    if (Result.MaxRating >= 0) and (Result.MinRating > Result.MaxRating) then
      raise EConvertError.Create('Рейтинг — нижняя граница выше верхней.');
  end;
end;

// Перезапуск таймера откладывает запрос до паузы во вводе.
procedure TfrmMain.SearchChanged(Sender: TObject);
begin
  if FResetting then Exit;
  FSearchTimer.Enabled := False;
  if (Trim(FSearchText.Text) = '') or (Sender <> FSearchText) then
    SearchNow(Sender)
  else
    FSearchTimer.Enabled := True;
end;

// Enter запускает поиск сразу, Escape очищает только текст.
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

// Помечаем ошибку, чтобы не передавать предыдущую выборку дальше.
procedure TfrmMain.SearchNow(Sender: TObject);
begin
  FSearchTimer.Enabled := False;
  try
    DoSearch(SelectedFilmID(dmCinema.dsFilms.DataSet), False);
  except
    on E: Exception do
    begin
      FInvalidSelection := True;
      sbDatabase.SimpleText := 'Не удалось применить условия. Исправьте ввод или нажмите «Сбросить».';
      FSearchInfo.Caption := 'Ошибка поиска: ' + E.Message;
      FSearchInfo.Hint := E.Message;
      FSearchInfo.ShowHint := True;
    end;
  end;
end;

// В режиме перехода Locate ищет только внутри отобранных строк.
procedure TfrmMain.DoSearch(KeepID: Integer; AfterWrite: Boolean);
var
  FieldName, S, QueryText, Note: string;
  Rows: TDataSet;
  Conditions: TFilmFilter;
  Missing: Boolean;
begin
  FSearchTimer.Enabled := False;
  FInvalidSelection := True;
  FSearchInfo.ShowHint := False;
  if FSearchField.ItemIndex = 1 then FieldName := 'director'
  else FieldName := 'title';
  S := Trim(FSearchText.Text);
  QueryText := '';
  if FFilterText.Checked then QueryText := S;
  Conditions := ReadOptions;
  dmCinema.FilterFilms(FieldName, QueryText, Conditions);
  FMainCatalog.ApplySort;
  Rows := dmCinema.dsFilms.DataSet;
  Missing := False;
  if (KeepID > 0) and (AfterWrite or (S = '')) then
    Missing := Rows.IsEmpty or not Rows.Locate('id', KeepID, []);
  if FUse.Checked then FToggle.Caption := 'Фильтры: вкл.'
  else FToggle.Caption := 'Фильтры';
  Note := Format('Записей: %d из %d', [Rows.RecordCount, dmCinema.tblFilms.RecordCount]);
  sbDatabase.SimpleText := Note + '    |    ' + FDatabasePath;
  if Rows.IsEmpty then Note := Note + '   •   Совпадений нет. Измените условия или сбросьте всё.'
  else if AfterWrite and Missing then Note := Note + '   •   Запись вне отбора'
  else if (S <> '') and not FFilterText.Checked and not AfterWrite then
  begin
    if Rows.Locate(FieldName, S, [loCaseInsensitive, loPartialKey]) then
      Note := Note + '   •   Найдено по началу строки'
    else Note := Note + '   •   Начало строки не совпало. Попробуйте «Фильтровать».';
  end
  else if FFilterText.Checked then Note := Note + '   •   По любой части текста'
  else Note := Note + '   •   Переход по началу строки';
  FInvalidSelection := False;
  FSearchInfo.Caption := Note;
  FSearchInfo.Hint := Note;
  FSearchInfo.ShowHint := True;
end;

// Обновляем обе таблицы, оставляя выбранный жанр без изменений.
procedure TfrmMain.ReloadLists(AllID, DetailID: Integer; const Action: string);
var
  Note: string;
begin
  try
    Note := Action;
    FInvalidSelection := True;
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
    DoSearch(AllID, True);
    sbDatabase.SimpleText := Note + '   |   ' + sbDatabase.SimpleText;
  except
    on E: Exception do
      MessageDlg(Action + '. Перезапустите программу для обновления списка.' +
        sLineBreak + E.Message, mtWarning, [mbOK], 0);
  end;
end;

// Одинаковая проверка для команд меню, иконок, кнопок фрейма и двойного щелчка.
// Если после ввода выделение сменилось, пользователь должен увидеть новую строку.
function TfrmMain.ActionRows(Catalog: TCatalogFrame; Adding: Boolean): TDataSet;
var
  Rows: TDataSet;
  PreviousID: Integer;
  Pending: Boolean;
begin
  Result := nil;
  Pending := False;
  PreviousID := 0;
  if Catalog = FMainCatalog then
  begin
    Pending := FSearchTimer.Enabled;
    if Pending then
    begin
      PreviousID := SelectedFilmID(dmCinema.dsFilms.DataSet);
      SearchNow(Self);
    end;
    if FInvalidSelection then
    begin
      ShowMessage('Исправьте условия поиска или нажмите «Сбросить».');
      Exit;
    end;
  end;
  Rows := Catalog.gridRows.DataSource.DataSet;
  if (Rows = nil) or not Rows.Active then
  begin
    ShowMessage('Список фильмов недоступен.');
    Exit;
  end;
  if not Adding then
  begin
    if Rows.IsEmpty then
    begin
      ShowMessage('В списке нет выбранного фильма.');
      Exit;
    end;
    if Pending and (PreviousID <> SelectedFilmID(Rows)) then
    begin
      ShowMessage('Список обновился. Проверьте выбранный фильм и повторите действие.');
      Exit;
    end;
  end;
  Result := Rows;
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
procedure TfrmMain.RunCard(Sender: TObject; Adding: Boolean; InitialGenreID: Integer);
var
  Rows: TDataSet;
  ID, GenreID, AllID, DetailID: Integer;
begin
  Rows := ActionRows(TCatalogFrame(Sender), Adding);
  if Rows = nil then Exit;
  AllID := SelectedFilmID(dmCinema.dsFilms.DataSet);
  DetailID := SelectedFilmID(dmCinema.tblGenreFilms);
  GenreID := 0;
  ID := 0;
  if Adding then
  begin
    if InitialGenreID > 0 then
      GenreID := InitialGenreID
    else if (Rows = dmCinema.tblGenreFilms) and not chkAllFilms.Checked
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
  D: TForm;
begin
  Rows := ActionRows(TCatalogFrame(Sender), False);
  if Rows = nil then Exit;
  ID := SelectedFilmID(Rows);
  if ID = 0 then Exit;
  Question := Format('Удалить фильм «%s» (%d г., код %d)?',
    [Rows.FieldByName('title').AsString, Rows.FieldByName('release_year').AsInteger,
     ID]) + sLineBreak + 'Восстановить запись из программы будет нельзя.';
  D := CreateMessageDialog(Question, mtConfirmation, [mbYes, mbNo], mbNo,
    ['Да', 'Нет']);
  try
    D.Caption := 'Удаление фильма';
    D.Position := poMainFormCenter;
    if D.ShowModal <> mrYes then Exit;
  finally
    D.Free;
  end;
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
  if Assigned(FStartGlass) then FStartGlass.Enabled := False;
  if Assigned(FGlass) then FGlass.Pause;
  OnResize := nil;
  if Assigned(pages) then pages.OnChange := nil;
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
function TfrmMain.GlassPractice(const Op: string; Args: TJSONObject): string;
var
  Item: TCatalogItem;
  Y, Minutes: Integer;
  TitleText, DirectorText, ScoreText: string;
  Score: Double;
  Settings: TFormatSettings;
begin
  if Op = 'clear' then
    memFilms.Clear
  else if Op = 'examples' then
    btnLoadExamplesClick(nil)
  else if (Op = 'film') or (Op = 'genre') then
  begin
    if Op = 'genre' then
      Item := TGenre.Create(Args.GetValue<string>('name', ''))
    else
    begin
      TitleText := Args.GetValue<string>('title', '');
      DirectorText := Args.GetValue<string>('director', '');
      if not TryStrToInt(Trim(Args.GetValue<string>('year', '')), Y) then
        raise ECatalogValidation.Create('Введите год выпуска целым числом.');
      if not TryStrToInt(Trim(Args.GetValue<string>('duration', '')), Minutes) then
        raise ECatalogValidation.Create('Введите длительность целым числом.');
      ScoreText := Trim(Args.GetValue<string>('rating', ''));
      if ScoreText = '' then
        Item := TFilm.Create(TitleText, DirectorText, Y, Minutes)
      else
      begin
        Settings := TFormatSettings.Create;
        Settings.DecimalSeparator := '.';
        Settings.ThousandSeparator := #0;
        ScoreText := StringReplace(ScoreText, ',', '.', [rfReplaceAll]);
        if not TryStrToFloat(ScoreText, Score, Settings) then
          raise ECatalogValidation.Create('Проверьте рейтинг или оставьте поле пустым.');
        Item := TFilm.Create(TitleText, DirectorText, Y, Minutes, Score);
      end;
    end;
    try
      ShowItem(Item);
    finally
      Item.Free;
    end;
  end
  else if Op <> 'read' then
    raise Exception.Create('Неизвестная команда практики.');
  Result := memFilms.Text;
end;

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
