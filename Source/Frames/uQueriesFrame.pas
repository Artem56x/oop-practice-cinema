unit uQueriesFrame;

interface

uses
  System.Classes, System.SysUtils, Data.DB, Data.Win.ADODB,
  Vcl.Controls, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.ComCtrls, Vcl.DBGrids;

type
  TQueriesTab = class(TTabSheet)
  private
    FMainDB, FStudyDB: TADOConnection;
    FQuery: TADOQuery;
    FSource: TDataSource;
    FGrid: TDBGrid;
    FEditor: TMemo;
    FStatus: TStatusBar;
    FStudyFile: string;
    FReport, FGenre: TComboBox;
    FMinimum, FStartYear, FEndYear: TEdit;
    FPreset: array[0..4] of TButton;
    FRun: TButton;
    FToolbar: TPanel;
    procedure ArrangeQueries(Sender: TObject);
    procedure ReportChanged(Sender: TObject);
    procedure ReportClick(Sender: TObject);
    procedure ReportBar(Bar: TPanel);
    procedure LabClick(Sender: TObject);
    procedure Build;
    procedure RunSQL(DB: TADOConnection; const SQLText: string; ReportNo: Integer = 0);
    procedure PresetClick(Sender: TObject);
    procedure StudyClick(Sender: TObject);
  public
    class procedure Attach(Pages: TPageControl; DB: TADOConnection;
      const DBPath: string); static;
  end;

implementation

uses Vcl.Dialogs, Vcl.Forms, System.RegularExpressions, uQueries, uClasses, uFilmService;

type
  TStudyWindow = class(TForm)
  private
    DB: TADOConnection;
    Films: TADOTable;
    Source: TDataSource;
    FilmTitle, Director, ReleaseYear, Minutes: TEdit;
    Genres: TComboBox;
    Info: TLabel;
    FLabels: array[0..4] of TLabel;
    FCommands: array[0..3] of TButton;
    FTable: TDBGrid;
    procedure ArrangeStudy(Sender: TObject);
    procedure ShowRow(Sender: TObject; Field: TField);
    procedure Command(Sender: TObject);
    procedure ExecuteAction(ActionNo: Integer);
    function ConfirmGroup(GenreID: Integer): Integer;
  public
    procedure Setup(const ProviderName, FileName: string);
  end;

procedure TStudyWindow.ArrangeStudy(Sender: TObject);
var
  W, G, B, I, Wide, GridH: Integer;
  function Px(N: Integer): Integer;
  begin
    Result := (N * CurrentPPI + 48) div 96;
  end;

  procedure Place(C: TControl; Index, X, Size: Integer);
  begin
    FLabels[Index].Left := X;
    FLabels[Index].Top := Px(10);
    C.SetBounds(X, Px(34), Size, Px(28));
  end;

begin
  if csDestroying in ComponentState then Exit;
  G := Px(9);
  W := ClientWidth - 2 * G;
  if W < Px(560) then Exit;
  Wide := (W - 4 * G - Px(164)) div 3;
  Place(FilmTitle, 0, G, Wide);
  Place(Director, 1, 2 * G + Wide, Wide);
  Place(ReleaseYear, 2, 3 * G + 2 * Wide, Px(74));
  Place(Minutes, 3, 4 * G + 2 * Wide + Px(74), Px(90));
  Place(Genres, 4, 5 * G + 2 * Wide + Px(164), Wide);
  B := (W - 3 * G) div 4;
  for I := 0 to 3 do
    FCommands[I].SetBounds(G + I * (B + G), Px(74), B, Px(38));
  Info.SetBounds(G, Px(118), W, Px(42));
  GridH := ClientHeight - Px(172);
  if GridH < Px(60) then GridH := Px(60);
  FTable.SetBounds(G, Px(162), W, GridH);
end;

procedure TStudyWindow.Setup(const ProviderName, FileName: string);
const
  Names: array[0..3] of string = ('Добавить через SQL', 'Изменить через SQL',
    'Удалить через SQL', 'Жанр в избранное…');
var
  Grid: TDBGrid;
  Q: TADOQuery;
  Btn: TButton;
  I, LabelIndex: Integer;
  function Px(N: Integer): Integer;
  begin
    Result := (N * CurrentPPI + 48) div 96;
  end;

  procedure LabelAt(const S: string; X: Integer);
  var L: TLabel;
  begin
    L := TLabel.Create(Self);
    FLabels[LabelIndex] := L;
    Inc(LabelIndex);
    L.Parent := Self;
    L.SetBounds(X, 14, 90, 22);
    L.Caption := S;
  end;

  function Input(const S: string; X, W, MaxLen: Integer): TEdit;
  begin
    LabelAt(S, X);
    Result := TEdit.Create(Self);
    Result.Parent := Self;
    Result.SetBounds(X, 40, W, 28);
    Result.MaxLength := MaxLen;
  end;

  procedure Column(const Key, S: string; W: Integer);
  var Col: TColumn;
  begin
    Col := Grid.Columns.Add;
    Col.FieldName := Key;
    Col.Title.Caption := S;
    Col.Width := Px(W);
  end;

begin
  Caption := 'Урок 1.15  |  Изменения только в study.accdb';
  Position := poScreenCenter;
  BorderStyle := bsSizeable;
  LabelIndex := 0;
  Constraints.MinWidth := Px(736);
  Constraints.MinHeight := Px(350);
  ClientWidth := Px(940);
  ClientHeight := Px(540);
  with Monitor.WorkareaRect do
  begin
    if Self.Width > Right - Left then Self.Width := Right - Left;
    if Self.Height > Bottom - Top then Self.Height := Bottom - Top;
  end;
  DB := TADOConnection.Create(Self);
  DB.LoginPrompt := False;
  DB.ConnectionString := 'Provider=' + ProviderName + ';Data Source="' +
    FileName + '";Persist Security Info=False;';
  DB.Open;
  FilmTitle := Input('Название', 12, 258, 150);
  Director := Input('Режиссёр', 280, 224, 120);
  ReleaseYear := Input('Год', 514, 78, 4);
  Minutes := Input('Минуты', 602, 86, 9);
  LabelAt('Жанр', 698);
  Genres := TComboBox.Create(Self);
  Genres.Parent := Self;
  Genres.SetBounds(698, 40, 230, 28);
  Genres.Style := csDropDownList;
  Q := TADOQuery.Create(nil);
  try
    Q.Connection := DB;
    Q.SQL.Text := 'SELECT [id], [genre_name] FROM [Genres] ORDER BY [genre_name]';
    Q.Open;
    while not Q.Eof do
    begin
      Genres.Items.AddObject(Q.Fields[1].AsString, TObject(NativeInt(Q.Fields[0].AsInteger)));
      Q.Next;
    end;
  finally
    Q.Free;
  end;
  for I := 0 to 3 do
  begin
    Btn := TButton.Create(Self);
    Btn.Parent := Self;
    Btn.SetBounds(12 + 230 * I, 84, 224, 38);
    FCommands[I] := Btn;
    Btn.Caption := Names[I];
    Btn.Tag := I;
    Btn.OnClick := Command;
  end;
  Info := TLabel.Create(Self);
  Info.Parent := Self;
  Info.AutoSize := False;
  Info.WordWrap := True;
  Info.SetBounds(12, 136, 912, 24);
  Info.Caption := 'Выбери строку для правки. Для добавления замени значения в полях и нажми «Добавить через SQL».';
  Films := TADOTable.Create(Self);
  Films.Connection := DB;
  Films.TableName := 'Films';
  Films.CursorLocation := clUseClient;
  Films.CursorType := ctStatic;
  Films.LockType := ltReadOnly;
  Films.Open;
  Source := TDataSource.Create(Self);
  Source.AutoEdit := False;
  Source.DataSet := Films;
  Grid := TDBGrid.Create(Self);
  Grid.Parent := Self;
  Grid.SetBounds(12, 170, 916, 354);
  Grid.ReadOnly := True;
  Column('id', 'ID', 46);
  Column('title', 'Название', 272);
  Column('director', 'Режиссёр', 220);
  Column('release_year', 'Год', 62);
  Column('duration_min', 'Мин.', 64);
  Column('genre_id', 'ID жанра', 86);
  Column('is_favorite', 'Избранное', 110);
  Grid.DataSource := Source;
  FTable := Grid;
  OnResize := ArrangeStudy;
  ArrangeStudy(nil);
  Source.OnDataChange := ShowRow;
  ShowRow(Source, nil);
end;

procedure TStudyWindow.ShowRow(Sender: TObject; Field: TField);
begin
  if csDestroying in ComponentState then Exit;
  if not Films.Active then Exit;
  if Films.IsEmpty then
  begin
    FilmTitle.Clear;
    Director.Clear;
    ReleaseYear.Clear;
    Minutes.Clear;
    Genres.ItemIndex := -1;
    Exit;
  end;
  FilmTitle.Text := Films.FieldByName('title').AsString;
  Director.Text := Films.FieldByName('director').AsString;
  ReleaseYear.Text := Films.FieldByName('release_year').AsString;
  Minutes.Text := Films.FieldByName('duration_min').AsString;
  Genres.ItemIndex := Genres.Items.IndexOfObject(
    TObject(NativeInt(Films.FieldByName('genre_id').AsInteger)));
end;

// Предварительный SELECT и групповой UPDATE используют одно условие.
function TStudyWindow.ConfirmGroup(GenreID: Integer): Integer;
var
  Q: TADOQuery;
  Lines: TStringList;
begin
  Result := 0;
  Q := TADOQuery.Create(nil);
  try
    Q.Connection := DB;
    Q.SQL.Text := StudyPreview;
    Q.Parameters.ParamByName('pGenre').Value := GenreID;
    Q.Open;
    Lines := TStringList.Create;
    try
      while not Q.Eof do
      begin
        Lines.Add(Q.Fields[0].AsString + '  ' + Q.Fields[1].AsString);
        Q.Next;
      end;
      if Lines.Count = 0 then
        ShowMessage('Нет фильмов этого жанра, которые можно добавить в избранное.')
      else if MessageDlg(Format('Добавить в избранное в study.accdb? Жанр «%s», строк: %d',
        [Genres.Text, Lines.Count]) + sLineBreak + Lines.Text,
        mtConfirmation, [mbYes, mbNo], 0, mbNo) = mrYes then
        Result := Lines.Count;
    finally
      Lines.Free;
    end;
  finally
    Q.Free;
  end;
end;

procedure TStudyWindow.ExecuteAction(ActionNo: Integer);
var
  Q: TADOQuery;
  Model: TFilm;
  ID, Y, M, GenreID, Expected, Changed: Integer;
  TitleValue, DirectorValue, Verb: string;
begin
  Expected := 1;
  ID := 0;
  GenreID := 0;
  if ActionNo in [1, 2] then
  begin
    if Films.IsEmpty then raise Exception.Create('Сначала выбери фильм.');
    ID := Films.FieldByName('id').AsInteger;
    if ActionNo = 1 then Verb := 'Изменить' else Verb := 'Удалить';
    if MessageDlg(Format('%s фильм №%d «%s» в study.accdb?',
      [Verb, ID, Films.FieldByName('title').AsString]),
      mtConfirmation, [mbYes, mbNo], 0, mbNo) <> mrYes then Exit;
  end;
  if ActionNo <> 2 then
  begin
    if Genres.ItemIndex < 0 then raise Exception.Create('Выбери жанр.');
    GenreID := Integer(NativeInt(Genres.Items.Objects[Genres.ItemIndex]));
  end;
  if ActionNo = 3 then
  begin
    Expected := ConfirmGroup(GenreID);
    if Expected = 0 then Exit;
  end;
  Q := TADOQuery.Create(nil);
  try
    Q.Connection := DB;
    Q.SQL.Text := StudyCommands[ActionNo];
    if ActionNo in [0, 1] then
    begin
      if not TryStrToInt(Trim(ReleaseYear.Text), Y) then raise Exception.Create('Проверь год.');
      if not TryStrToInt(Trim(Minutes.Text), M) then raise Exception.Create('Проверь длительность.');
      Model := TFilm.Create(Trim(FilmTitle.Text), Trim(Director.Text), Y, M);
      try
        TitleValue := Model.Title;
        DirectorValue := Model.Director;
      finally
        Model.Free;
      end;
      if TFilmService.FindID(DB, TitleValue, DirectorValue, Y, ID) <> 0 then
        raise Exception.Create('Такой фильм уже есть в учебной базе.');
      Q.Parameters.ParamByName('pTitle').Value := TitleValue;
      Q.Parameters.ParamByName('pDirector').Value := DirectorValue;
      Q.Parameters.ParamByName('pYear').Value := Y;
      Q.Parameters.ParamByName('pMinutes').Value := M;
    end;
    if ActionNo <> 2 then Q.Parameters.ParamByName('pGenre').Value := GenreID;
    if ActionNo in [1, 2] then Q.Parameters.ParamByName('pID').Value := ID;
    DB.BeginTrans;
    try
      Changed := Q.ExecSQL;
      if Changed <> Expected then
        raise Exception.CreateFmt('Ожидалось %d строк, получено %d. Операция отменена.',
          [Expected, Changed]);
      DB.CommitTrans;
    except
      if DB.InTransaction then DB.RollbackTrans;
      raise;
    end;
    Info.Caption := Format('study.accdb  |  Ожидалось: %d  |  RowsAffected: %d', [Expected, Changed]);
    try
      Films.Requery;
      if ActionNo = 0 then ID := TFilmService.FindID(DB, TitleValue, DirectorValue, Y, 0);
      if ActionNo in [0, 1] then Films.Locate('id', ID, []);
      ShowRow(Source, nil);
    except
      on E: Exception do
        ShowMessage('Изменения уже сохранены. Открой окно заново. ' + E.Message);
    end;
  finally
    Q.Free;
  end;
end;

procedure TStudyWindow.Command(Sender: TObject);
begin
  try
    ExecuteAction(Integer(TButton(Sender).Tag));
  except
    on E: Exception do ShowMessage(E.Message);
  end;
end;

procedure TQueriesTab.LabClick(Sender: TObject);
var
  Win: TStudyWindow;
begin
  try
    if not FileExists(FStudyFile) then raise Exception.Create('Нет файла ' + FStudyFile);
    if FQuery.Connection = FStudyDB then
    begin
      FQuery.Close;
      FStatus.SimpleText := 'После изменений выполни учебный SELECT повторно.';
      FStatus.Hint := FStatus.SimpleText;
    end;
    FStudyDB.Close;
    Win := TStudyWindow.CreateNew(Self);
    try
      Win.Setup(FMainDB.Provider, FStudyFile);
      Win.ShowModal;
    finally
      Win.Free;
    end;
  except
    on E: Exception do ShowMessage(E.Message);
  end;
end;


class procedure TQueriesTab.Attach(Pages: TPageControl; DB: TADOConnection;
  const DBPath: string);
var
  Tab: TQueriesTab;
begin
  Tab := TQueriesTab.Create(Pages);
  try
    Tab.Caption := 'Запросы';
    Tab.PageControl := Pages;
    Tab.FMainDB := DB;
    Tab.FStudyFile := ExtractFilePath(DBPath) + 'study.accdb';
    Tab.Build;
  except
    on E: Exception do
    begin
      Tab.Free;
      ShowMessage('Не удалось создать вкладку запросов. ' + E.Message);
    end;
  end;
end;

procedure TQueriesTab.ArrangeQueries(Sender: TObject);
var
  I, W, B, G, ParamW, RunW, SelectorW, EditorH: Integer;
  function Px(N: Integer): Integer;
  begin
    Result := (N * CurrentPPI + 48) div 96;
  end;

begin
  if csDestroying in ComponentState then Exit;
  G := Px(6);
  W := ClientWidth - 2 * G;
  if W < Px(570) then Exit;
  B := (W - 4 * G) div 5;
  FToolbar.Height := Px(96);
  for I := 0 to 4 do
    FPreset[I].SetBounds(G + I * (B + G), Px(6), B, Px(36));
  RunW := B;
  ParamW := Px(204);
  if W > Px(930) then ParamW := Px(260);
  SelectorW := W - RunW - ParamW - 2 * G;
  FReport.SetBounds(G, Px(56), SelectorW, Px(28));
  FGenre.SetBounds(FReport.Left + SelectorW + G, Px(56), ParamW, Px(28));
  FMinimum.SetBounds(FGenre.Left, Px(56), ParamW, Px(28));
  FStartYear.SetBounds(FGenre.Left, Px(56), (ParamW - G) div 2, Px(28));
  FEndYear.SetBounds(FStartYear.Left + FStartYear.Width + G, Px(56),
    (ParamW - G) div 2, Px(28));
  FRun.SetBounds(G + W - RunW, Px(50), RunW, Px(38));
  EditorH := ClientHeight div 5;
  if EditorH < Px(64) then EditorH := Px(64);
  if EditorH > Px(150) then EditorH := Px(150);
  if FEditor.Height <> EditorH then FEditor.Height := EditorH;
end;

procedure TQueriesTab.ReportBar(Bar: TPanel);
var
  I: Integer;
  Btn: TButton;
  List: TADOQuery;

  function Box(X, W: Integer): TComboBox;
  begin
    Result := TComboBox.Create(Bar);
    Result.Parent := Bar;
    Result.Style := csDropDownList;
    Result.SetBounds(X, 56, W, 30);
  end;

  function Input(X: Integer; const Initial, Help: string): TEdit;
  begin
    Result := TEdit.Create(Bar);
    Result.Parent := Bar;
    Result.SetBounds(X, 56, 94, 30);
    Result.Text := Initial;
    Result.TextHint := Help;
    Result.Hint := Help;
    Result.ShowHint := True;
  end;

begin
  FReport := Box(6, 352);
  for I := Low(ReportNames) to High(ReportNames) do FReport.Items.Add(ReportNames[I]);
  FGenre := Box(366, 194);
  List := TADOQuery.Create(nil);
  try
    List.Connection := FMainDB;
    List.SQL.Text := 'SELECT [genre_name] FROM [Genres] ORDER BY [genre_name]';
    List.Open;
    while not List.Eof do
    begin
      FGenre.Items.Add(List.Fields[0].AsString);
      List.Next;
    end;
  finally
    List.Free;
  end;
  FGenre.ItemIndex := FGenre.Items.IndexOf('Боевик');
  if (FGenre.ItemIndex < 0) and (FGenre.Items.Count > 0) then FGenre.ItemIndex := 0;
  FMinimum := Input(366, '8', 'Рейтинг от');
  FStartYear := Input(366, '2025', 'С года');
  FEndYear := Input(466, '2026', 'По год');
  Btn := TButton.Create(Bar);
  Btn.Parent := Bar;
  Btn.SetBounds(590, 50, 142, 38);
  Btn.Caption := 'Выполнить';
  FRun := Btn;
  Btn.OnClick := ReportClick;
  FReport.ItemIndex := 0;
  FReport.OnChange := ReportChanged;
  ReportChanged(nil);
end;

procedure TQueriesTab.ReportChanged(Sender: TObject);
begin
  FGenre.Visible := FReport.ItemIndex = 1;
  FMinimum.Visible := FReport.ItemIndex = 2;
  FStartYear.Visible := FReport.ItemIndex = 3;
  FEndYear.Visible := FStartYear.Visible;
end;

procedure TQueriesTab.ReportClick(Sender: TObject);
begin
  try
    RunSQL(FMainDB, '', FReport.ItemIndex + 1);
  except
    on E: Exception do
    begin
      FStatus.SimpleText := 'Запрос не выполнен. ' + E.Message;
      FStatus.Hint := FStatus.SimpleText;
      ShowMessage(E.Message);
    end;
  end;
end;

procedure TQueriesTab.Build;
var
  Bar: TPanel;
  Btn: TButton;
  I: Integer;
begin
  FStudyDB := TADOConnection.Create(Self);
  FStudyDB.LoginPrompt := False;
  FQuery := TADOQuery.Create(Self);
  FQuery.CursorLocation := clUseClient;
  FQuery.CursorType := ctStatic;
  FQuery.LockType := ltReadOnly;
  FQuery.ParamCheck := False;
  FSource := TDataSource.Create(Self);
  FSource.AutoEdit := False;
  FSource.DataSet := FQuery;

  Bar := TPanel.Create(Self);
  Bar.Parent := Self;
  Bar.Align := alTop;
  Bar.BevelOuter := bvNone;
  FToolbar := Bar;
  Bar.Height := 98;
  ReportBar(Bar);
  for I := 0 to 4 do
  begin
    Btn := TButton.Create(Bar);
    Btn.Parent := Bar;
    Btn.SetBounds(6 + I * 146, 6, 142, 36);
    Btn.Caption := TQueryManager.ButtonText(I);
    Btn.Tag := I;
    FPreset[I] := Btn;
    Btn.OnClick := PresetClick;
  end;

  FEditor := TMemo.Create(Self);
  FEditor.Parent := Self;
  FEditor.Top := Bar.Height + 1;
  FEditor.Height := 116;
  FEditor.Align := alTop;
  FEditor.Font.Name := 'Consolas';
  FEditor.ScrollBars := ssBoth;
  FEditor.WordWrap := False;
  FEditor.Text := TQueryManager.QueryText(0);
  FEditor.ReadOnly := not FileExists(FStudyFile);
  if not FEditor.ReadOnly then
  begin
    Btn := TButton.Create(Self);
    Btn.Parent := Self;
    Btn.Top := Bar.Height + FEditor.Height + 2;
    Btn.Height := (36 * CurrentPPI + 48) div 96;
    Btn.Caption := 'Выполнить SELECT на учебной копии (study.accdb)';
    Btn.Align := alTop;
    Btn.OnClick := StudyClick;
    Btn := TButton.Create(Self);
    Btn.Parent := Self;
    Btn.Top := Bar.Height + FEditor.Height + (42 * CurrentPPI + 48) div 96;
    Btn.Height := (36 * CurrentPPI + 48) div 96;
    Btn.Caption := 'Урок 1.15  |  Изменения через SQL в study.accdb';
    Btn.Align := alTop;
    Btn.OnClick := LabClick;
  end;

  FStatus := TStatusBar.Create(Self);
  FStatus.Parent := Self;
  FStatus.Align := alBottom;
  FStatus.SimplePanel := True;
  FStatus.ShowHint := True;
  FStatus.SimpleText := 'Выбери готовый запрос для основной базы.';
  FGrid := TDBGrid.Create(Self);
  FGrid.Parent := Self;
  FGrid.Align := alClient;
  FGrid.ReadOnly := True;
  FGrid.DataSource := FSource;
  OnResize := ArrangeQueries;
  ArrangeQueries(nil);
end;

procedure TQueriesTab.RunSQL(DB: TADOConnection; const SQLText: string; ReportNo: Integer);
var
  I: Integer;
  Origin, Line: string;
  Field: TField;
begin
  if DB = FMainDB then Origin := 'Каталог' else Origin := 'Учебная копия';
  FQuery.Close;
  FQuery.Connection := DB;
  if ReportNo > 0 then
  begin
    Line := TQueryManager.PrepareReport(FQuery, ReportNo, FGenre.Text,
      FMinimum.Text, FStartYear.Text, FEndYear.Text);
    FEditor.Text := Line;
  end
  else
  begin
    FQuery.ParamCheck := False;
    FQuery.Parameters.Clear;
    FQuery.SQL.Text := SQLText;
    Line := SQLText;
  end;
  FQuery.Open;
  for I := 0 to FQuery.FieldCount - 1 do
  begin
    Field := FQuery.Fields[I];
    if Field.DisplayWidth > 40 then Field.DisplayWidth := 40;
    if Field.DisplayWidth < 10 then Field.DisplayWidth := 10;
    if (SameText(Field.FieldName, 'Рейтинг') or
        SameText(Field.FieldName, 'Средний рейтинг') or
        SameText(Field.FieldName, 'Среднее минут')) and (Field is TNumericField) then
      TNumericField(Field).DisplayFormat := '0.0';
  end;
  Line := StringReplace(Line, #13, ' ', [rfReplaceAll]);
  Line := StringReplace(Line, #10, ' ', [rfReplaceAll]);
  FStatus.SimpleText := Format('%s | Строк: %d | %s', [Origin, FQuery.RecordCount, Line]);
  FStatus.Hint := FStatus.SimpleText;
end;

procedure TQueriesTab.PresetClick(Sender: TObject);
var
  S: string;
begin
  try
    // Для основной базы SQL всегда берётся из готового списка.
    S := TQueryManager.QueryText(TButton(Sender).Tag);
    FEditor.Text := S;
    RunSQL(FMainDB, S);
  except
    on E: Exception do
    begin
      FStatus.SimpleText := 'Ошибка готового запроса';
      FStatus.Hint := E.Message;
      ShowMessage(E.Message);
    end;
  end;
end;

procedure TQueriesTab.StudyClick(Sender: TObject);
var
  S: string;
begin
  try
    FQuery.Close;
    S := Trim(FEditor.Text);
    if S.EndsWith(';') then S := Trim(Copy(S, 1, Length(S) - 1));
    // Учебное ограничение: один SELECT без создания таблиц и внешних путей.
    if not TRegEx.IsMatch(S, '(?i)^SELECT\s') or
       TRegEx.IsMatch(S, '(?i);|\\|:|\b(INTO|INSERT|DELETE|UPDATE|DROP|ALTER|CREATE|EXEC|IN)\b') then
      raise Exception.Create('Введи один SELECT без INTO, IN и внешних путей.');
    if not FStudyDB.Connected then
    begin
      if not FileExists(FStudyFile) then
        raise Exception.Create('Не найдена учебная копия ' + FStudyFile);
      FStudyDB.ConnectionString := 'Provider=' + FMainDB.Provider +
        ';Data Source="' + FStudyFile + '";Mode=Read;Persist Security Info=False;';
      FStudyDB.Mode := cmRead;
      FStudyDB.Open;
    end;
    RunSQL(FStudyDB, S);
  except
    on E: Exception do
    begin
      FStatus.SimpleText := 'Ошибка учебного SELECT';
      FStatus.Hint := E.Message;
      ShowMessage('Проверь учебный запрос. ' + E.Message);
    end;
  end;
end;

end.
