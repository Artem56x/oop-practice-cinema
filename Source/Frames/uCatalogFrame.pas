unit uCatalogFrame;

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, Data.Win.ADODB, Vcl.Graphics, Vcl.Dialogs, Data.DB, Vcl.Controls, Vcl.Forms, Vcl.ExtCtrls,
  Vcl.StdCtrls, Vcl.Grids, Vcl.DBGrids, Vcl.DBCtrls;

type
  TCatalogFrame = class(TFrame)
    pnlTools: TPanel;
    navRows: TDBNavigator;
    lblMode: TLabel;
    gridRows: TDBGrid;
  private
    FOpenCard, FAddFilm, FDeleteFilm: TNotifyEvent;
    FAdd, FEdit, FDelete: TButton;
    FSortBox: TComboBox;
    FDirection: TButton;
    FKeys, FHeaders: TStringList;
    FPhotoFolder: string;
    FPreview: TImage;
    FNotice: TLabel;
    procedure DrawCinema(Sender: TObject);
    procedure BuildSortBar;
    procedure TitleClicked(Column: TColumn);
    procedure SortChanged(Sender: TObject);
    procedure ReverseClick(Sender: TObject);
    procedure PaintHeaders;
    procedure CommitSort;
    function SourceName(const NameInGrid: string): string;
    procedure DataChanged(Sender: TObject; Field: TField);
    procedure AddClick(Sender: TObject);
    procedure DeleteClick(Sender: TObject);
    function AddButton(const AText: string; X: Integer; Handler: TNotifyEvent): TButton;
    procedure CardClick(Sender: TObject);
    procedure Bind(AHost: TWinControl; ASource: TDataSource);
    procedure AddColumn(const AField, ATitle: string; AWidth: Integer);
  public
    destructor Destroy; override;
    procedure ApplySort;
    procedure ResetSort;
    property OnAddFilm: TNotifyEvent read FAddFilm write FAddFilm;
    property OnDeleteFilm: TNotifyEvent read FDeleteFilm write FDeleteFilm;
    property OnOpenCard: TNotifyEvent read FOpenCard write FOpenCard;
    procedure ShowFilms(AHost: TWinControl; ASource: TDataSource; IsCatalog: Boolean = False);
    procedure EnablePosters(const Folder: string);
    procedure ShowGenres(AHost: TWinControl; ASource: TDataSource);
  end;

implementation

uses uPosterService, System.Types;

{$R *.dfm}

// Оба элемента управления используют одну текущую запись.
procedure TCatalogFrame.Bind(AHost: TWinControl; ASource: TDataSource);
begin
  Parent := AHost;
  Align := alClient;
  gridRows.DataSource := ASource;
  navRows.DataSource := ASource;
end;

// Добавляем только видимые поля, задаём заголовок и ширину.
procedure TCatalogFrame.AddColumn(const AField, ATitle: string; AWidth: Integer);
var
  Col: TColumn;
begin
  Col := gridRows.Columns.Add;
  Col.FieldName := AField;
  Col.Title.Caption := ATitle;
  Col.Width := MulDiv(AWidth, CurrentPPI, 96);
end;

// Одинаковая команда для кнопки и двойного щелчка по фильму.
procedure TCatalogFrame.CardClick(Sender: TObject);
begin
  if Assigned(FOpenCard) then FOpenCard(Self);
end;

// Кнопки размещаются второй строкой, чтобы поместиться в узкой панели.
function TCatalogFrame.AddButton(const AText: string; X: Integer;
  Handler: TNotifyEvent): TButton;
begin
  Result := TButton.Create(Self);
  Result.Parent := pnlTools;
  Result.SetBounds(MulDiv(X, CurrentPPI, 96), MulDiv(48, CurrentPPI, 96),
    MulDiv(88, CurrentPPI, 96), MulDiv(30, CurrentPPI, 96));
  Result.Caption := AText;
  Result.OnClick := Handler;
end;

// Знак Cinema рисуется средствами VCL, без внешнего файла.
procedure TCatalogFrame.DrawCinema(Sender: TObject);
var
  Logo: TPaintBox;
  R, X, Y: Integer;
begin
  Logo := TPaintBox(Sender);
  X := Logo.Width div 2;
  Y := Logo.Height div 2;
  R := (Logo.Height * 3) div 10;
  with Logo.Canvas do
  begin
    Brush.Color := $0034231C;
    Pen.Color := Brush.Color;
    RoundRect(X - 2 * R, Y - R, X + 2 * R, Y + R, R div 2, R div 2);
    Brush.Color := $00FFE38A;
    Pen.Color := Brush.Color;
    Polygon([Point(X - R div 3, Y - R div 2), Point(X + R div 2, Y),
      Point(X - R div 3, Y + R div 2)]);
  end;
end;

procedure TCatalogFrame.EnablePosters(const Folder: string);
var
  Panel: TPanel;
  Logo: TPaintBox;
  function Px(N: Integer): Integer;
  begin
    Result := MulDiv(N, CurrentPPI, 96);
  end;
begin
  FPhotoFolder := Folder;
  Panel := TPanel.Create(Self);
  Panel.Parent := Self;
  Panel.Align := alRight;
  Panel.Width := Px(180);
  Panel.BevelOuter := bvNone;
  Panel.ParentBackground := False;
  Panel.Color := clWhite;
  Panel.Padding.Left := Px(8);
  Panel.Padding.Right := Px(8);
  Panel.Padding.Top := Px(4);
  Panel.Padding.Bottom := Px(8);
  Logo := TPaintBox.Create(Self);
  Logo.Parent := Panel;
  Logo.Height := Px(38);
  Logo.Align := alTop;
  Logo.OnPaint := DrawCinema;
  FPreview := TImage.Create(Self);
  FPreview.Parent := Panel;
  FPreview.Align := alClient;
  FPreview.Center := True;
  FPreview.Stretch := True;
  FPreview.Proportional := True;
  FNotice := TLabel.Create(Self);
  FNotice.Parent := Panel;
  FNotice.AutoSize := False;
  FNotice.Alignment := taCenter;
  FNotice.Layout := tlCenter;
  FNotice.WordWrap := True;
  FNotice.Align := alClient;
  FNotice.Caption := 'Выберите фильм';
end;

// При пустом списке разрешено только добавление.
procedure TCatalogFrame.DataChanged(Sender: TObject; Field: TField);
var
  Rows: TDataSet;
begin
  Rows := TDataSource(Sender).DataSet;
  FAdd.Enabled := Assigned(Rows);
  if FAdd.Enabled then FAdd.Enabled := Rows.Active;
  FEdit.Enabled := False;
  if FAdd.Enabled then FEdit.Enabled := not Rows.IsEmpty;
  FDelete.Enabled := FEdit.Enabled;
  if Assigned(FPreview) then
  begin
    if FEdit.Enabled then
      FNotice.Caption := TPosterService.Preview(FPhotoFolder,
        Rows.FieldByName('photo').AsString, FPreview.Picture)
    else
    begin
      FPreview.Picture.Assign(nil);
      FNotice.Caption := 'Выберите фильм';
    end;
    FNotice.Visible := FNotice.Caption <> '';
    FPreview.Visible := not FNotice.Visible;
  end;
end;

// Вызываем команду главной формы для текущей вкладки.
procedure TCatalogFrame.AddClick(Sender: TObject);
begin
  if Assigned(FAddFilm) then FAddFilm(Self);
end;

// Подтверждение выполняет форма с доступом к выбранному фильму.
procedure TCatalogFrame.DeleteClick(Sender: TObject);
begin
  if Assigned(FDeleteFilm) then FDeleteFilm(Self);
end;

// Каталог без технического ключа и имени файла постера.
procedure TCatalogFrame.ShowFilms(AHost: TWinControl; ASource: TDataSource; IsCatalog: Boolean);
begin
  lblMode.Visible := False;
  gridRows.OnDblClick := CardClick;
  pnlTools.Height := MulDiv(86, CurrentPPI, 96);
  FAdd := AddButton('Добавить', 8, AddClick);
  FEdit := AddButton('Изменить', 100, CardClick);
  FDelete := AddButton('Удалить', 192, DeleteClick);
  if IsCatalog then
  begin
    AddColumn('title_year', 'Название (год)', 260);
    AddColumn('director', 'Режиссёр', 190);
    AddColumn('genre_text', 'Жанр', 135);
    AddColumn('release_year', 'Год', 80);
    AddColumn('duration_text', 'Длительность', 150);
    AddColumn('rating', 'Рейтинг', 110);
    AddColumn('age_category', 'Возраст', 100);
    AddColumn('film_format', 'Формат', 100);
    AddColumn('country', 'Страна', 210);
    BuildSortBar;
  end
  else
  begin
    AddColumn('title', 'Название фильма', 237);
    AddColumn('director', 'Режиссёр', 182);
    AddColumn('genre_id', 'Жанр', 114);
    AddColumn('release_year', 'Год', 52);
    AddColumn('duration_min', 'Минуты', 64);
    AddColumn('rating', 'Рейтинг', 64);
    AddColumn('age_category', 'Возраст', 66);
    AddColumn('film_format', 'Формат', 65);
    AddColumn('country', 'Страна', 185);
  end;
  Bind(AHost, ASource);
  ASource.OnDataChange := DataChanged;
  DataChanged(ASource, nil);
end;

// Справочник использует собственный набор данных.
procedure TCatalogFrame.ShowGenres(AHost: TWinControl; ASource: TDataSource);
begin
  lblMode.Visible := False;
  AddColumn('genre_name', 'Название жанра', 228);
  Bind(AHost, ASource);
end;

// Порядок ключей соответствует их приоритету при сортировке.
destructor TCatalogFrame.Destroy;
begin
  FHeaders.Free;
  FKeys.Free;
  inherited;
end;

// Вычисляемые строки заменяем исходными полями перед передачей в ADO.
function TCatalogFrame.SourceName(const NameInGrid: string): string;
begin
  Result := NameInGrid;
  if SameText(Result, 'title_year') then Result := 'title'
  else if SameText(Result, 'duration_text') then Result := 'duration_min';
end;

// Второй способ управления порядком доступен без щелчков по заголовкам.
procedure TCatalogFrame.BuildSortBar;
var
  I: Integer;
  L: TLabel;
  function Px(N: Integer): Integer;
  begin
    Result := MulDiv(N, CurrentPPI, 96);
  end;
begin
  FHeaders := TStringList.Create;
  FKeys := TStringList.Create;
  L := TLabel.Create(Self);
  L.Parent := pnlTools;
  L.Left := Px(207);
  L.Top := Px(18);
  L.Caption := 'Сортировать по';
  FSortBox := TComboBox.Create(Self);
  FSortBox.Parent := pnlTools;
  FSortBox.Style := csDropDownList;
  FSortBox.SetBounds(Px(325), Px(13), Px(174), Px(25));
  FSortBox.Items.Add('Исходный порядок');
  for I := 0 to gridRows.Columns.Count - 1 do
  begin
    FHeaders.Add(gridRows.Columns[I].FieldName + '=' +
      gridRows.Columns[I].Title.Caption);
    FSortBox.Items.Add(FHeaders.ValueFromIndex[I]);
  end;
  FSortBox.ItemIndex := 0;
  FSortBox.OnChange := SortChanged;
  FDirection := TButton.Create(Self);
  FDirection.Parent := pnlTools;
  FDirection.SetBounds(Px(506), Px(10), Px(186), Px(32));
  FDirection.OnClick := ReverseClick;
  L := TLabel.Create(Self);
  L.Parent := pnlTools;
  L.Left := Px(306);
  L.Top := Px(56);
  L.Caption := 'Shift + щелчок по заголовку добавляет уровень';
  gridRows.OnTitleClick := TitleClicked;
  PaintHeaders;
end;

// Подписи храним по имени поля, чтобы стрелки не накапливались.
procedure TCatalogFrame.PaintHeaders;
var
  I, K, H: Integer;
  Col: TColumn;
  S: string;
begin
  FSortBox.ItemIndex := 0;
  FDirection.Enabled := FKeys.Count > 0;
  FDirection.Caption := 'Направление';
  for I := 0 to gridRows.Columns.Count - 1 do
  begin
    Col := gridRows.Columns[I];
    H := FHeaders.IndexOfName(Col.FieldName);
    if H < 0 then Continue;
    S := FHeaders.ValueFromIndex[H];
    K := FKeys.IndexOfName(Col.FieldName);
    if K >= 0 then
    begin
      Col.Title.Font.Style := [fsBold];
      if FKeys.ValueFromIndex[K] = 'ASC' then S := S + ' ▲'
      else S := S + ' ▼';
      if FKeys.Count > 1 then S := S + IntToStr(K + 1);
      if K = 0 then
      begin
        FSortBox.ItemIndex := H + 1;
        if FKeys.ValueFromIndex[K] = 'ASC' then
          FDirection.Caption := '▲ По возрастанию'
        else FDirection.Caption := '▼ По убыванию';
      end;
    end
    else Col.Title.Font.Style := [];
    Col.Title.Caption := S;
  end;
end;

// Повторно применяем порядок после поиска, фильтрации и сохранения карточки.
procedure TCatalogFrame.ApplySort;
var
  Q: TADOQuery;
  I, ID: Integer;
  S: string;
begin
  if not Assigned(FKeys) then Exit;
  if not (gridRows.DataSource.DataSet is TADOQuery) then Exit;
  Q := TADOQuery(gridRows.DataSource.DataSet);
  if not Q.Active then Exit;
  S := '';
  for I := 0 to FKeys.Count - 1 do
  begin
    if S <> '' then S := S + ', ';
    S := S + SourceName(FKeys.Names[I]) + ' ' + FKeys.ValueFromIndex[I];
  end;
  if S <> '' then S := S + ', id ASC';
  if Q.Sort <> S then
  begin
    ID := 0;
    if not Q.IsEmpty then ID := Q.FieldByName('id').AsInteger;
    Q.DisableControls;
    try
      Q.Sort := S;
      if ID > 0 then Q.Locate('id', ID, []);
    finally
      Q.EnableControls;
    end;
  end;
  PaintHeaders;
end;

// При ошибке ADO возвращаем стандартный порядок.
procedure TCatalogFrame.CommitSort;
begin
  try
    ApplySort;
  except
    on E: Exception do
    begin
      FKeys.Clear;
      PaintHeaders;
      MessageDlg('Ошибка сортировки. Сбросьте условия поиска.' +
        sLineBreak + E.Message, mtError, [mbOK], 0);
    end;
  end;
end;

// Восстанавливаем исходный порядок по ID.
procedure TCatalogFrame.ResetSort;
begin
  if not Assigned(FKeys) then Exit;
  FKeys.Clear;
  PaintHeaders;
  CommitSort;
end;

// Цикл ASC, DESC, сброс. Shift сохраняет предыдущие уровни.
procedure TCatalogFrame.TitleClicked(Column: TColumn);
var
  Key, Old: string;
begin
  Key := Column.FieldName;
  if FHeaders.IndexOfName(Key) < 0 then Exit;
  Old := FKeys.Values[Key];
  if GetKeyState(VK_SHIFT) >= 0 then
  begin
    if FKeys.Count > 1 then Old := '';
    FKeys.Clear;
  end;
  if Old = '' then FKeys.Values[Key] := 'ASC'
  else if Old = 'ASC' then FKeys.Values[Key] := 'DESC'
  else FKeys.Values[Key] := '';
  CommitSort;
end;

// Выбор в списке начинает новую сортировку.
procedure TCatalogFrame.SortChanged(Sender: TObject);
begin
  FKeys.Clear;
  if FSortBox.ItemIndex > 0 then
    FKeys.Values[FHeaders.Names[FSortBox.ItemIndex - 1]] := 'ASC';
  CommitSort;
end;

// Кнопка меняет направление первого уровня.
procedure TCatalogFrame.ReverseClick(Sender: TObject);
var Key: string;
begin
  if FKeys.Count = 0 then Exit;
  Key := FKeys.Names[0];
  if FKeys.Values[Key] = 'ASC' then FKeys.Values[Key] := 'DESC'
  else FKeys.Values[Key] := 'ASC';
  CommitSort;
end;

end.
