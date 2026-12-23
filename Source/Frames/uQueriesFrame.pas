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
    procedure Build;
    procedure RunSQL(DB: TADOConnection; const SQLText: string);
    procedure PresetClick(Sender: TObject);
    procedure StudyClick(Sender: TObject);
  public
    class procedure Attach(Pages: TPageControl; DB: TADOConnection;
      const DBPath: string); static;
  end;

implementation

uses Vcl.Dialogs, System.RegularExpressions, uQueries;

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
  Bar.Height := 48;
  for I := 0 to 4 do
  begin
    Btn := TButton.Create(Bar);
    Btn.Parent := Bar;
    Btn.SetBounds(6 + I * 146, 6, 142, 36);
    Btn.Caption := TQueryManager.ButtonText(I);
    Btn.Tag := I;
    Btn.OnClick := PresetClick;
  end;

  FEditor := TMemo.Create(Self);
  FEditor.Parent := Self;
  FEditor.Top := Bar.Height + 1;
  FEditor.Height := 148;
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
    Btn.Height := 36;
    Btn.Caption := 'Выполнить SELECT на учебной копии (study.accdb)';
    Btn.Align := alTop;
    Btn.OnClick := StudyClick;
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
end;

procedure TQueriesTab.RunSQL(DB: TADOConnection; const SQLText: string);
var
  I: Integer;
  Origin, Line: string;
  Field: TField;
begin
  if DB = FMainDB then Origin := 'Каталог' else Origin := 'Учебная копия';
  FQuery.Close;
  FQuery.Connection := DB;
  FQuery.SQL.Text := SQLText;
  FQuery.Open;
  for I := 0 to FQuery.FieldCount - 1 do
  begin
    Field := FQuery.Fields[I];
    if Field.DisplayWidth > 40 then Field.DisplayWidth := 40;
    if Field.DisplayWidth < 10 then Field.DisplayWidth := 10;
    if SameText(Field.FieldName, 'Рейтинг') and (Field is TNumericField) then
      TNumericField(Field).DisplayFormat := '0.0';
  end;
  Line := StringReplace(SQLText, #13, ' ', [rfReplaceAll]);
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
