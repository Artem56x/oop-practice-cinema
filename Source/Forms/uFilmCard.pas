unit uFilmCard;

interface

uses
  System.SysUtils, System.Classes, Data.DB, Data.Win.ADODB,
  Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Mask,
  Vcl.DBCtrls, Vcl.Dialogs, Vcl.Graphics, Vcl.Imaging.jpeg, Vcl.Imaging.pngimage;

type
  TfrmFilmCard = class(TForm)
    tblCard: TADOTable;
    dsCard: TDataSource;
    qryGenreList: TADOQuery;
    dsGenreList: TDataSource;
    imgPoster: TImage;
    lblMissing: TLabel;
    lblField0: TLabel;
    dbTitle: TDBEdit;
    lblField1: TLabel;
    dbDirector: TDBEdit;
    lblField2: TLabel;
    dbGenreId: TDBLookupComboBox;
    lblField3: TLabel;
    dbFilmFormat: TDBComboBox;
    lblField4: TLabel;
    dbAgeCategory: TDBEdit;
    lblField5: TLabel;
    dbReleaseYear: TDBEdit;
    lblField6: TLabel;
    dbDurationMin: TDBEdit;
    lblField7: TLabel;
    dbRating: TDBEdit;
    lblField8: TLabel;
    dbCountry: TDBEdit;
    lblField9: TLabel;
    dbFilmDescription: TDBMemo;
    lblField10: TLabel;
    dbPhoto: TDBEdit;
    lblField11: TLabel;
    dbCreatedAt: TDBEdit;
    lblField12: TLabel;
    dbId: TDBEdit;
    dbIsFavorite: TDBCheckBox;
    btnSave: TButton;
    btnCancel: TButton;
    procedure btnSaveClick(Sender: TObject);
    procedure btnCancelClick(Sender: TObject);
    procedure tblCardBeforePost(DataSet: TDataSet);
  private
    FCanPost: Boolean;
    procedure LoadPoster(const AFolder: string);
    procedure Prepare(AID: Integer; const AFolder: string);
  public
    class function EditFilm(AOwner: TComponent; AID: Integer;
      const AFolder: string): Boolean;
  end;

implementation

uses
  uData, uClasses;

{$R *.dfm}

// Карточка существует только до закрытия диалога. Крестик тоже отменяет правку.
class function TfrmFilmCard.EditFilm(AOwner: TComponent; AID: Integer;
  const AFolder: string): Boolean;
var
  Card: TfrmFilmCard;
begin
  Card := TfrmFilmCard.Create(AOwner);
  try
    Card.Prepare(AID, AFolder);
    try
      Result := Card.ShowModal = mrOk;
    finally
      if Card.tblCard.State in [dsEdit, dsInsert] then
        Card.tblCard.Cancel;
    end;
  finally
    Card.Free;
  end;
end;

// Список жанров карточки не связан с выбранным жанром главного окна.
procedure TfrmFilmCard.Prepare(AID: Integer; const AFolder: string);
begin
  qryGenreList.Connection := dmCinema.conCinema;
  qryGenreList.SQL.Text := 'SELECT [id], [genre_name] FROM [Genres] ORDER BY [genre_name]';
  qryGenreList.Open;
  tblCard.Connection := dmCinema.conCinema;
  tblCard.Open;
  // Один знак после запятой при просмотре и редактировании рейтинга.
  with (tblCard.FieldByName('rating') as TNumericField) do
  begin
    DisplayFormat := '0.0';
    EditFormat := '0.0';
  end;
  if not tblCard.Locate('id', AID, []) then
    raise Exception.Create('Фильм не найден. Обновите каталог.');
  Caption := 'Карточка фильма — ' + tblCard.FieldByName('title').AsString;
  LoadPoster(AFolder);
  tblCard.Edit;
end;

// Отсутствие изображения не мешает работе с полями фильма.
procedure TfrmFilmCard.LoadPoster(const AFolder: string);
var
  FileName: string;
begin
  FileName := ExtractFileName(tblCard.FieldByName('photo').AsString);
  if (FileName = '') or (Pos(':', FileName) > 0) then Exit;
  FileName := IncludeTrailingPathDelimiter(AFolder) + FileName;
  if not FileExists(FileName) then Exit;
  try
    imgPoster.Picture.LoadFromFile(FileName);
    lblMissing.Visible := False;
  except
    on E: Exception do
      lblMissing.Caption := 'Ошибка чтения постера';
  end;
end;

// Перед записью используем те же проверки TFilm, что и на учебной вкладке.
procedure TfrmFilmCard.tblCardBeforePost(DataSet: TDataSet);
var
  Film: TFilm;
  Kind: string;
begin
  if not FCanPost then Abort;
  if DataSet.FieldByName('genre_id').IsNull then
    raise ECatalogValidation.Create('Выберите жанр.');
  Kind := DataSet.FieldByName('film_format').AsString;
  if (Kind <> '') and (Kind <> '2D') and (Kind <> '3D') then
    raise ECatalogValidation.Create('Выберите 2D или 3D.');
  Film := TFilm.Create(DataSet.FieldByName('title').AsString,
    DataSet.FieldByName('director').AsString,
    DataSet.FieldByName('release_year').AsInteger,
    DataSet.FieldByName('duration_min').AsInteger);
  try
    if not DataSet.FieldByName('rating').IsNull then
      Film.Rating := DataSet.FieldByName('rating').AsFloat;
    DataSet.FieldByName('title').AsString := Film.Title;
    DataSet.FieldByName('director').AsString := Film.Director;
  finally
    Film.Free;
  end;
end;

// При ошибке оставляем форму открытой для исправления.
procedure TfrmFilmCard.btnSaveClick(Sender: TObject);
begin
  FCanPost := True;
  try
    try
      tblCard.Post;
      ModalResult := mrOk;
    except
      on E: Exception do
        MessageDlg('Не удалось сохранить фильм.' + sLineBreak + E.Message,
          mtError, [mbOK], 0);
    end;
  finally
    FCanPost := False;
  end;
end;

// Отменяем буфер правки без записи в Access.
procedure TfrmFilmCard.btnCancelClick(Sender: TObject);
begin
  tblCard.Cancel;
  ModalResult := mrCancel;
end;

end.
