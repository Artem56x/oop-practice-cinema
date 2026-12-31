unit uFilmCard;

interface

uses
  System.SysUtils, System.Classes, System.JSON, Data.DB, Data.Win.ADODB,
  Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Mask,
  Vcl.DBCtrls, Vcl.Dialogs, Vcl.Graphics, Vcl.Imaging.jpeg, Vcl.Imaging.pngimage;

type
  TfrmFilmCard = class(TForm)
    scrollFields: TScrollBox;
    pnlActions: TPanel;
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
    btnChoosePoster: TButton;
    btnRemovePoster: TButton;

    btnCancel: TButton;
    procedure btnChoosePosterClick(Sender: TObject);
    procedure btnRemovePosterClick(Sender: TObject);
    procedure btnSaveClick(Sender: TObject);
    procedure btnCancelClick(Sender: TObject);
    procedure tblCardBeforePost(DataSet: TDataSet);
  private
    FCanPost: Boolean;
    FPhotoFolder, FPendingName, FCreatedFile: string;
    FPending: TMemoryStream;
    procedure LoadPoster(const AFolder: string);
    procedure Prepare(AID, AGenreID: Integer; const AFolder: string);
    procedure PostCard;
  public
    class function SaveGlass(AID: Integer; Fields: TJSONObject;
      const Folder, NewName: string; Pending: TMemoryStream; const VideoPath: string): Integer;
    class function EditFilm(AOwner: TComponent; var AID: Integer; AGenreID: Integer;
      const AFolder: string): Boolean;
  end;

implementation

uses
  uCinemaDesk, uTrailerService, System.IOUtils, uData, uFilmService, uPosterService, Vcl.ExtDlgs;

{$R *.dfm}

// Карточка существует только до закрытия диалога. Крестик тоже отменяет правку.
class function TfrmFilmCard.EditFilm(AOwner: TComponent; var AID: Integer; AGenreID: Integer;
  const AFolder: string): Boolean;
var
  Card: TfrmFilmCard;
begin
  Card := TfrmFilmCard.Create(AOwner);
  try
    Card.Prepare(AID, AGenreID, AFolder);
    // При недостатке места прокручиваются только поля карточки.
    with Card.Monitor.WorkareaRect do
    begin
      if Card.Width > Right - Left then Card.Width := Right - Left;
      if Card.Height > Bottom - Top then Card.Height := Bottom - Top;
    end;
    try
      
    CinemaEditor(Card);
      Result := Card.ShowModal = mrOk;
      if Result then AID := Card.tblCard.FieldByName('id').AsInteger;
    finally
      if Card.tblCard.State in [dsEdit, dsInsert] then
        Card.tblCard.Cancel;
    end;
  finally
    Card.FPending.Free;
    Card.Free;
  end;
end;

// Список жанров карточки не связан с выбранным жанром главного окна.
procedure TfrmFilmCard.Prepare(AID, AGenreID: Integer; const AFolder: string);
begin
  FPhotoFolder := AFolder;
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
  if AID = 0 then
  begin
    Caption := 'Новый фильм';
    tblCard.Append;
    tblCard.FieldByName('created_at').AsDateTime := Now;
    tblCard.FieldByName('is_favorite').AsBoolean := False;
    tblCard.FieldByName('rating').Clear;
    tblCard.FieldByName('photo').Clear;
    LoadPoster(AFolder);
    if AGenreID > 0 then tblCard.FieldByName('genre_id').AsInteger := AGenreID
    else tblCard.FieldByName('genre_id').Clear;
    Exit;
  end;
  if not tblCard.Locate('id', AID, []) then
    raise Exception.Create('Фильм не найден. Обновите каталог.');
  Caption := 'Карточка фильма — ' + tblCard.FieldByName('title').AsString;
  LoadPoster(AFolder);
  tblCard.Edit;
end;

// Отсутствие изображения не мешает работе с полями фильма.
procedure TfrmFilmCard.LoadPoster(const AFolder: string);
begin
  lblMissing.Caption := TPosterService.Preview(AFolder,
    tblCard.FieldByName('photo').AsString, imgPoster.Picture);
  lblMissing.Visible := lblMissing.Caption <> '';
  btnRemovePoster.Enabled := tblCard.FieldByName('photo').AsString <> '';
end;

procedure TfrmFilmCard.btnChoosePosterClick(Sender: TObject);
var
  Picker: TOpenPictureDialog;
  Buffer: TMemoryStream;
  Candidate: TPicture;
  NewFile: string;
begin
  Picker := TOpenPictureDialog.Create(nil);
  try
    Picker.Title := 'Выберите постер фильма';
    Picker.Filter := 'Постеры (*.jpg, *.jpeg, *.png)|*.jpg;*.jpeg;*.png';
    Picker.Options := [ofFileMustExist, ofPathMustExist, ofNoChangeDir, ofEnableSizing];
    if not Picker.Execute then Exit;
    Buffer := TMemoryStream.Create;
    try
      Candidate := TPicture.Create;
      try
        try
          NewFile := TPosterService.NewName(Picker.FileName);
          TPosterService.ReadPicture(Picker.FileName, Buffer, Candidate);
          tblCard.FieldByName('photo').AsString := NewFile;
          FreeAndNil(FPending);
          FPending := Buffer;
          Buffer := nil;
          FPendingName := NewFile;
          imgPoster.Picture.Assign(Candidate);
          lblMissing.Visible := False;
          btnRemovePoster.Enabled := True;
        except
          on E: Exception do
            MessageDlg('Не удалось загрузить постер.' + sLineBreak + E.Message,
              mtError, [mbOK], 0);
        end;
      finally
        Candidate.Free;
      end;
    finally
      Buffer.Free;
    end;
  finally
    Picker.Free;
  end;
end;

// Изменение касается только редактируемой записи. Файл может быть общим.
procedure TfrmFilmCard.btnRemovePosterClick(Sender: TObject);
begin
  tblCard.FieldByName('photo').Clear;
  FreeAndNil(FPending);
  FPendingName := '';
  LoadPoster(FPhotoFolder);
end;

// Перед записью используем те же проверки TFilm, что и на учебной вкладке.
procedure TfrmFilmCard.tblCardBeforePost(DataSet: TDataSet);
begin
  if not FCanPost then Abort;
  TFilmService.Validate(dmCinema.conCinema, DataSet);
  if Assigned(FPending) then
    FCreatedFile := TPosterService.Store(FPhotoFolder, FPendingName, FPending);
end;

// При ошибке оставляем форму открытой для исправления.
procedure TfrmFilmCard.PostCard;
begin
  FCreatedFile := '';
  FCanPost := True;
  try
    try
      tblCard.Post;
      FCreatedFile := '';

    except
      on E: Exception do
      begin
        if (FCreatedFile <> '') and (tblCard.State in [dsInsert, dsEdit]) then
          if not System.SysUtils.DeleteFile(FCreatedFile) then
          begin
            ShowMessage('Не удалось убрать новую копию: ' + FCreatedFile);
            FPendingName := TPosterService.NewName(FPendingName);
            tblCard.FieldByName('photo').AsString := FPendingName;
          end;
        FCreatedFile := '';
        raise;
      end;
    end;
  finally
    FCanPost := False;
  end;
end;

procedure TfrmFilmCard.btnSaveClick(Sender: TObject);
begin
  try
    PostCard;
    ModalResult := mrOk;
  except
    on E: Exception do
      MessageDlg('Не удалось сохранить фильм.' + sLineBreak + E.Message,
        mtError, [mbOK], 0);
  end;
end;

// Форма создаётся только при сохранении. Между нажатиями в Glass нет
// открытого буфера редактирования ADO и не удерживается блокировка записи.
class function TfrmFilmCard.SaveGlass(AID: Integer; Fields: TJSONObject;
  const Folder, NewName: string; Pending: TMemoryStream; const VideoPath: string): Integer;
var
  Card: TfrmFilmCard;
  S, PhotoMode, Mode, URL, VideoID, Dest, NewVideo: string;
  GenreID: Integer;
  Rating: Double;
  Settings: TFormatSettings;

  function Input(const Key: string): string;
  begin
    if not (Fields.GetValue(Key) is TJSONString) then
      raise Exception.Create('Неполные данные карточки. Откройте её заново.');
    Result := Fields.GetValue(Key).Value;
  end;

  procedure PutText(const Key, Column, CaptionText: string);
  var
    V: string;
    Field: TField;
  begin
    V := Input(Key);
    Field := Card.tblCard.FieldByName(Column);
    if (Field.DataType in [ftString, ftWideString, ftFixedChar, ftFixedWideChar])
       and (Field.Size > 0) and (Length(V) > Field.Size) then
      raise Exception.CreateFmt('Поле «%s» допускает до %d символов.', [CaptionText, Field.Size]);
    if Trim(V) = '' then Field.Clear
    else Field.AsString := V;
  end;

begin
  Card := TfrmFilmCard.Create(nil);
  try
    Card.dsCard.Enabled := False;
    Card.Prepare(AID, 0, Folder);
    try
      S := Input('genre');
      if (S = '') or not Card.qryGenreList.Locate('genre_name', S, []) then
        raise Exception.Create('Выберите существующий жанр.');
      GenreID := Card.qryGenreList.FieldByName('id').AsInteger;
      Card.tblCard.FieldByName('genre_id').AsInteger := GenreID;
      PutText('title', 'title', 'Название');
      PutText('director', 'director', 'Режиссёр');
      PutText('country', 'country', 'Страна');
      PutText('age', 'age_category', 'Возраст');
      PutText('format', 'film_format', 'Формат');
      PutText('description', 'film_description', 'Описание');
      Card.tblCard.FieldByName('release_year').AsInteger := StrToInt(Input('year'));
      Card.tblCard.FieldByName('duration_min').AsInteger := StrToInt(Input('duration'));
      Card.tblCard.FieldByName('is_favorite').AsBoolean := Fields.GetValue<Boolean>('fav');
      S := Trim(Input('rating'));
      if S = '' then Card.tblCard.FieldByName('rating').Clear
      else if S <> 'keep' then
      begin
        Settings := TFormatSettings.Create;
        Settings.DecimalSeparator := '.';
        if not TryStrToFloat(StringReplace(S, ',', '.', [rfReplaceAll]), Rating, Settings) then
          raise Exception.Create('Введите рейтинг от 0 до 10.');
        Card.tblCard.FieldByName('rating').AsFloat := Rating;
      end;
      PhotoMode := Input('photo');
      if PhotoMode = 'remove' then Card.tblCard.FieldByName('photo').Clear
      else if PhotoMode = 'replace' then
      begin
        if (Pending = nil) or (NewName = '') or (Input('token') <> NewName) then
          raise Exception.Create('Выберите постер ещё раз.');
        // Имя создано в Delphi. Пользовательский путь из JS не принимаем.
        Card.tblCard.FieldByName('photo').AsString := NewName;
        Card.FPendingName := NewName;
        Card.FPending := Pending;
      end
      else if PhotoMode <> 'keep' then
        raise Exception.Create('Проверьте действие с постером.');
      Mode := Fields.GetValue<string>('videoMode', 'keep');
      if Fields.GetValue<Boolean>('videoURLChanged', False) then
      begin
        URL := Trim(Input('videoURL'));
        if URL = '' then Card.tblCard.FieldByName('trailer_url').Clear
        else
        begin
          VideoID := TTrailerService.YouTubeID(URL);
          if VideoID = '' then raise Exception.Create('Проверьте ссылку YouTube.');
          Card.tblCard.FieldByName('trailer_url').AsString :=
            'https://www.youtube.com/watch?v=' + VideoID;
        end;
      end;
      NewVideo := '';
      try
        if Mode = 'remove' then Card.tblCard.FieldByName('trailer_file').Clear
        else if Mode = 'replace' then
        begin
          Dest := TPath.Combine(ExtractFileDir(ExcludeTrailingPathDelimiter(Folder)), 'Trailers');
          S := TTrailerService.ImportMP4(Dest, VideoPath);
          NewVideo := TPath.Combine(Dest, S);
          Card.tblCard.FieldByName('trailer_file').AsString := S;
        end
        else if Mode <> 'keep' then raise Exception.Create('Проверьте действие с трейлером.');
        Card.PostCard;
      except
        if (NewVideo <> '') and (Card.tblCard.State in [dsInsert, dsEdit]) then
          if not System.SysUtils.DeleteFile(NewVideo) then
            ShowMessage('Не удалось удалить новую копию ' + NewVideo);
        raise;
      end;
      Result := Card.tblCard.FieldByName('id').AsInteger;
    finally
      Card.FPending := nil;  // буфер принадлежит TGlassView
      if Card.tblCard.State in [dsEdit, dsInsert] then Card.tblCard.Cancel;
    end;
  finally
    Card.Free;
  end;
end;

// Отменяем буфер правки без записи в Access.
procedure TfrmFilmCard.btnCancelClick(Sender: TObject);
begin
  tblCard.Cancel;
  ModalResult := mrCancel;
end;

end.
