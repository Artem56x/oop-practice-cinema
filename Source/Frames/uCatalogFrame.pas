unit uCatalogFrame;

interface

uses
  Winapi.Windows, System.Classes, Data.DB, Vcl.Controls, Vcl.Forms, Vcl.ExtCtrls,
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
    procedure DataChanged(Sender: TObject; Field: TField);
    procedure AddClick(Sender: TObject);
    procedure DeleteClick(Sender: TObject);
    function AddButton(const AText: string; X: Integer; Handler: TNotifyEvent): TButton;
    procedure CardClick(Sender: TObject);
    procedure Bind(AHost: TWinControl; ASource: TDataSource);
    procedure AddColumn(const AField, ATitle: string; AWidth: Integer);
  public
    property OnAddFilm: TNotifyEvent read FAddFilm write FAddFilm;
    property OnDeleteFilm: TNotifyEvent read FDeleteFilm write FDeleteFilm;
    property OnOpenCard: TNotifyEvent read FOpenCard write FOpenCard;
    procedure ShowFilms(AHost: TWinControl; ASource: TDataSource);
    procedure ShowGenres(AHost: TWinControl; ASource: TDataSource);
  end;

implementation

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
procedure TCatalogFrame.ShowFilms(AHost: TWinControl; ASource: TDataSource);
begin
  lblMode.Visible := False;
  gridRows.OnDblClick := CardClick;
  pnlTools.Height := MulDiv(86, CurrentPPI, 96);
  FAdd := AddButton('Добавить', 8, AddClick);
  FEdit := AddButton('Изменить', 100, CardClick);
  FDelete := AddButton('Удалить', 192, DeleteClick);
  AddColumn('title', 'Название фильма', 237);
  AddColumn('director', 'Режиссёр', 182);
  AddColumn('genre_id', 'Жанр', 114);
  AddColumn('release_year', 'Год', 52);
  AddColumn('duration_min', 'Минуты', 64);
  AddColumn('rating', 'Рейтинг', 64);
  AddColumn('age_category', 'Возраст', 66);
  AddColumn('film_format', 'Формат', 65);
  AddColumn('country', 'Страна', 185);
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

end.
