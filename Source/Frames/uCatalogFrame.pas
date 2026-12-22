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
    FOpenCard: TNotifyEvent;
    procedure CardClick(Sender: TObject);
    procedure Bind(AHost: TWinControl; ASource: TDataSource);
    procedure AddColumn(const AField, ATitle: string; AWidth: Integer);
  public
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

// Каталог без технического ключа и имени файла постера.
procedure TCatalogFrame.ShowFilms(AHost: TWinControl; ASource: TDataSource);
begin
  lblMode.Visible := False;
  gridRows.OnDblClick := CardClick;
  with TButton.Create(Self) do
  begin
    Parent := pnlTools;
    SetBounds(MulDiv(202, Self.CurrentPPI, 96), navRows.Top,
      MulDiv(124, Self.CurrentPPI, 96), navRows.Height);
    Caption := 'Карточка';
    OnClick := Self.CardClick;
  end;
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
end;

// Справочник использует собственный набор данных.
procedure TCatalogFrame.ShowGenres(AHost: TWinControl; ASource: TDataSource);
begin
  lblMode.Visible := False;
  AddColumn('genre_name', 'Название жанра', 228);
  Bind(AHost, ASource);
end;

end.
