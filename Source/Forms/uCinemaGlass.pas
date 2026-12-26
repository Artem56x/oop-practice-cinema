unit uCinemaGlass;

interface

uses
  System.SysUtils, System.Classes, System.Types, System.Generics.Collections, Data.DB,
  Vcl.Controls, Vcl.ExtCtrls, Vcl.Edge, Winapi.Windows;

type
  TGlassSource = function: TDataSet of object;
  TGlassAction = procedure(const Command: string; FilmID: Integer) of object;

  TGlassView = class(TPanel)
  private
    FEdge: TEdgeBrowser;
    FDispatch, FTimeout, FProbe: TTimer;
    FStage, FOutputKind, FScript: string;
    FBooting: Boolean;
    FOpening, FInitialNav, FInFlight, FSending, FRefresh: Boolean;
    FSession, FPhotoFolder, FHTML, FRequest, FFailure: string;
    FGetSource: TGlassSource;
    FCommand: TGlassAction;
    FAllowed: TDictionary<Integer, Boolean>;
    FReady, FBusy: Boolean;
    procedure CreatedWebView(Sender: TCustomEdgeBrowser; AResult: HRESULT);
    procedure CheckNavigation(Sender: TCustomEdgeBrowser; Args: TNavigationStartingEventArgs);
    procedure Probe(Sender: TObject);
    procedure BootPage;
    procedure ScriptDone(Sender: TCustomEdgeBrowser; AResult: HRESULT; const AResultObjectAsJson: string);
    procedure Arm(const Stage: string);
    procedure DetachBrowser;
    procedure DispatchRequest(Sender: TObject);
    procedure TimeOut(Sender: TObject);
    procedure QueueFailure(const Reason: string);
    procedure SendCatalog;
    procedure Output(const Kind, IdList: string);
    function ShortPoster(const Name: string): string;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure Start(const Folder: string; Provider: TGlassSource; Command: TGlassAction);
    procedure RunOutput(const Kind: string);
    procedure Resume;
    procedure Pause;
  end;

implementation

uses
  System.IOUtils, System.JSON, System.NetEncoding, System.Math, Winapi.ActiveX,
  Data.Win.ADODB, Vcl.Forms, Vcl.Graphics, Vcl.Imaging.jpeg, Vcl.Dialogs,
  uData, uPosterService, uExportService, uReportService;

function Encode64(const Bytes: TBytes): string;
begin
  Result := TNetEncoding.Base64.EncodeBytesToString(Bytes);
  Result := StringReplace(Result, #13, '', [rfReplaceAll]);
  Result := StringReplace(Result, #10, '', [rfReplaceAll]);
end;

constructor TGlassView.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  Align := alClient;
  BevelOuter := bvNone;
  ParentBackground := False;
  Color := $001F1510;
  Font.Color := clWhite;
  Caption := 'Загрузка Cinema…';
  FAllowed := TDictionary<Integer, Boolean>.Create;
  FDispatch := TTimer.Create(Self);
  FDispatch.Enabled := False;
  FDispatch.Interval := 10;
  FDispatch.OnTimer := DispatchRequest;
  FTimeout := TTimer.Create(Self);
  FTimeout.Enabled := False;
  FTimeout.Interval := 20000;
  FTimeout.OnTimer := TimeOut;
  FProbe := TTimer.Create(Self);
  FProbe.Enabled := False;
  FProbe.Interval := 85;
  FProbe.OnTimer := Probe;
end;

procedure TGlassView.DetachBrowser;
begin
  FProbe.Enabled := False;
  FTimeout.Enabled := False;
  FDispatch.Enabled := False;
  if Assigned(FEdge) then
  begin
    FEdge.OnExecuteScript := nil;
    FEdge.OnNavigationStarting := nil;
    FEdge.OnCreateWebViewCompleted := nil;
    FreeAndNil(FEdge);
  end;
end;

destructor TGlassView.Destroy;
begin
  if Assigned(FProbe) then DetachBrowser;
  FAllowed.Free;
  inherited;
end;

procedure TGlassView.Start(const Folder: string; Provider: TGlassSource; Command: TGlassAction);
var
  HtmlFile, ScriptFile, Dir: string;
  Token: TGUID;
begin
  FGetSource := Provider;
  FCommand := Command;
  FPhotoFolder := Folder;
  Dir := ExtractFilePath(ParamStr(0));
  if not FileExists(Dir + 'WebView2Loader.dll') then
    raise Exception.Create('Рядом с Practice.exe нет WebView2Loader.dll x64. Запустите подготовку Glass.');
  HtmlFile := ExtractFileDir(ExtractFileDir(dmCinema.DefaultPath)) + '\UI\Cinema.html';
  if not FileExists(HtmlFile) then
    raise Exception.Create('Не найден файл ' + HtmlFile);
  if CreateGUID(Token) <> 0 then raise Exception.Create('Не удалось открыть сеанс Cinema.');
  FSession := GUIDToString(Token);
  FHTML := TFile.ReadAllText(HtmlFile, TEncoding.UTF8);
  if (Pos('data-cinema="glass-4"', FHTML) = 0) or (Pos('@SESSION@', FHTML) = 0) then
    raise Exception.Create('[G00] Замените UI\Cinema.html файлом из исправления Glass.');
  FHTML := StringReplace(FHTML, '@SESSION@', FSession, [rfReplaceAll]);
  ScriptFile := ChangeFileExt(HtmlFile, '.js');
  if not FileExists(ScriptFile) then
    raise Exception.Create('[G00] Не найден ' + ScriptFile);
  FScript := TFile.ReadAllText(ScriptFile, TEncoding.UTF8);
  if Pos('CINEMA_GLASS_JS_4', FScript) = 0 then
    raise Exception.Create('[G00] Обновите UI\Cinema.js из того же архива.');
  FBooting := False;
  FFailure := '';
  FRequest := '';
  FInFlight := False;
  FReady := False;
  FOpening := False;
  FInitialNav := False;
  FSending := False;
  FRefresh := False;
  FEdge := TEdgeBrowser.Create(Self);
  FEdge.Align := alClient;
  Dir := System.SysUtils.GetEnvironmentVariable('LOCALAPPDATA');
  if Dir <> '' then FEdge.UserDataFolder := Dir + '\CinemaVCL\WebView2';
  FEdge.OnCreateWebViewCompleted := CreatedWebView;
  FEdge.OnNavigationStarting := CheckNavigation;
  FEdge.OnExecuteScript := ScriptDone;
  Arm('[G01] Создание WebView2');
  FEdge.Parent := Self;
  if not FEdge.WebViewCreated then FEdge.CreateWebView;
  FProbe.Enabled := True;
end;

procedure TGlassView.Arm(const Stage: string);
begin
  FStage := Stage;
  FTimeout.Enabled := False;
  FTimeout.Enabled := True;
end;

procedure TGlassView.CreatedWebView(Sender: TCustomEdgeBrowser; AResult: HRESULT);
begin
  if (Sender <> FEdge) or not Visible or (FFailure <> '') then Exit;
  if Failed(AResult) then
    QueueFailure('[G01] WebView2 не создан. HRESULT 0x' + IntToHex(Cardinal(AResult), 8))
  else if not FOpening and not FReady then
    Arm('[G02] Подготовка страницы');
  // Навигацию выполнит таймер после выхода из обработчика WebView2.
end;

// Принимаем только встроенную страницу при первом вызове NavigateToString.
// Переходы по ссылкам и перетаскивание файлов не открывают новые страницы.
procedure TGlassView.CheckNavigation(Sender: TCustomEdgeBrowser; Args: TNavigationStartingEventArgs);
var
  Uri: PWideChar;
  Address: string;
begin
  Uri := nil;
  Address := '';
  try
    if Succeeded(Args.ArgsInterface.Get_Uri(Uri)) and (Uri <> nil) then
      Address := string(Uri);
    if not FOpening and SameText(Address, 'about:blank') then Exit;
    if FInitialNav and (SameText(Address, 'about:blank') or
      (SameText(Copy(Address, 1, 14), 'data:text/html') and
        ((Pos(Copy(FSession, 2, 36), Address) > 0) or
         (Copy(Address, Pos(',', Address) + 1, MaxInt) =
           Encode64(TEncoding.UTF8.GetBytes(FHTML)))))) then
    begin
      FStage := '[G03-DOM] Ожидание разметки страницы';
      Exit;
    end;
    Args.ArgsInterface.Set_Cancel(1);
    if FInitialNav then
      QueueFailure('[G02] Переход к встроенной странице был заблокирован.');
  finally
    CoTaskMemFree(Uri);
  end;
end;

procedure TGlassView.QueueFailure(const Reason: string);
begin
  if (FFailure <> '') or not Visible then Exit;
  FTimeout.Enabled := False;
  FProbe.Enabled := False;
  FFailure := Reason;
  FDispatch.Enabled := True;
end;

procedure TGlassView.TimeOut(Sender: TObject);
begin
  QueueFailure(FStage + '. За 20 секунд ответ не получен.');
end;

procedure TGlassView.Probe(Sender: TObject);
var
  Script, Kind: string;
begin
  if not Visible or FBusy or FInFlight or FDispatch.Enabled or
    (FFailure <> '') or not FEdge.WebViewCreated then Exit;
  try
    if not FOpening then
    begin
      FOpening := True;
      FInitialNav := True;
      Arm('[G02] Открытие UI\Cinema.html');
      // Сохраняем штатные настройки движка при открытии документа.
      if not FEdge.NavigateToString(FHTML) then
        QueueFailure('[G02] WebView2 не принял UI\Cinema.html.');
      Exit;
    end;
    if FRefresh then
    begin
      FRefresh := False;
      SendCatalog;
      Exit;
    end;
    Kind := FOutputKind;
    FOutputKind := '';
    // Небольшой запрос работает и на начальной пустой странице WebView2.
    Script := '(()=>{const session="' + FSession + '";' +
      'const ui=window.__cinemaGlass4;' +
      'if(!ui||ui.session!==session){' +
      'const body=document.body;' +
      'if(document.readyState==="loading"||!body||!body.dataset.cinema)' +
      'return {session,action:"wait"};' +
      'if(body.dataset.cinema!=="glass-4"||body.dataset.session!==session)' +
      'return {session,action:"bootError",value:"Другая версия страницы или сеанса"};' +
      'return {session,action:"init"};}';
    if Kind <> '' then
      Script := Script + 'ui.output("' + Kind + '");';
    Script := Script + 'return ui.poll()})()';
    FInFlight := True;
    if FReady then Arm('[G05] Чтение команды');
    FEdge.ExecuteScript(Script);
  except
    on E: Exception do QueueFailure(FStage + '. ' + E.Message);
  end;
end;

// Вызывается один раз на документ. Код приложения хранится отдельно от HTML.
// Каталог передаём только после успешной установки обработчиков.
procedure TGlassView.BootPage;
var
  Script: string;
begin
  FInitialNav := False;
  FBooting := True;
  Arm('[G03-JS] Запуск UI\Cinema.js');
  Script := '(()=>{const session="' + FSession + '";try{' +
    'if(document.body.dataset.session!==session)throw Error("Сеанс страницы изменился");' +
    'const createUI=' + sLineBreak + FScript + sLineBreak + ';' +
    'const ui=createUI(session);' +
    'if(!ui||ui.session!==session||typeof ui.poll!=="function"||' +
    'typeof ui.receive!=="function"||typeof ui.output!=="function")' +
    'throw Error("Неполный интерфейс Cinema.js");' +
    'window.__cinemaGlass4=ui;return {session,action:"ready"}' +
    '}catch(e){return {session,action:"bootError",value:String(e).slice(0,190)}}})()';
  FInFlight := True;
  FEdge.ExecuteScript(Script);
end;

// Результаты браузера обрабатываем последовательно. Модальные окна
// открываются только из DispatchRequest, вне вызова WebView2.
procedure TGlassView.ScriptDone(Sender: TCustomEdgeBrowser; AResult: HRESULT;
  const AResultObjectAsJson: string);
var
  Raw: string;
begin
  if Sender <> FEdge then Exit;
  FInFlight := False;
  if not Visible or (FFailure <> '') or FRefresh then Exit;
  if Failed(AResult) then
  begin
    if not FReady and not FSending and not FBooting then
    begin
      FStage := '[G03] Запуск JavaScript, HRESULT 0x' + IntToHex(Cardinal(AResult), 8);
      Exit;
    end;
    QueueFailure(FStage + '. HRESULT 0x' + IntToHex(Cardinal(AResult), 8));
    Exit;
  end;
  if FReady and not FSending then FTimeout.Enabled := False;
  Raw := Trim(AResultObjectAsJson);
  if (Raw = '') or (Raw = 'null') then
  begin
    if FBooting then QueueFailure('[G03-JS] Нет результата выполнения UI\Cinema.js. Проверьте версию файла.')
    else if FSending then QueueFailure('[G04] Страница не подтвердила показ каталога.');
    Exit;
  end;
  if Length(Raw) > 65536 then
  begin
    QueueFailure('[G05] Слишком длинная команда интерфейса.');
    Exit;
  end;
  FRequest := Raw;
  FDispatch.Enabled := True;
end;

procedure TGlassView.Pause;
begin
  FDispatch.Enabled := False;
  FProbe.Enabled := False;
  FRequest := '';
  FOutputKind := '';
  FTimeout.Enabled := False;
  Visible := False;
end;

procedure TGlassView.RunOutput(const Kind: string);
begin
  if FReady and Visible and not FBusy and
    ((Kind = 'add') or (Kind = 'report') or (Kind = 'csv') or
     (Kind = 'xlsx') or (Kind = 'txt')) then FOutputKind := Kind;
end;

procedure TGlassView.Resume;
var
  Folder: string;
begin
  Visible := True;
  BringToFront;
  if (FFailure <> '') or not FReady or FSending or not FEdge.WebViewCreated then
  begin
    DetachBrowser;
    Folder := FPhotoFolder;
    Start(Folder, FGetSource, FCommand);
    Exit;
  end;
  FRefresh := True;
  Arm('[G04] Обновление каталога');
  FProbe.Enabled := True;
end;

procedure TGlassView.DispatchRequest(Sender: TObject);
var
  Msg: TJSONValue;
  Obj: TJSONObject;
  Cmd, Value, Raw: string;
  ID: Integer;
begin
  FDispatch.Enabled := False;
  if not Visible or FBusy then Exit;
  FBusy := True;
  try
    try
      if FFailure <> '' then raise Exception.Create(FFailure);
      Raw := FRequest;
      FRequest := '';
      Msg := TJSONObject.ParseJSONValue(Raw);
      if Msg is TJSONString then
      begin
        Raw := Msg.Value;
        Msg.Free;
        Msg := TJSONObject.ParseJSONValue(Raw);
      end;
      try
        if not (Msg is TJSONObject) then
        begin
          if not FReady then FStage := '[G03] Не распознан ответ JavaScript';
          Exit;
        end;
        Obj := TJSONObject(Msg);
        if Obj.GetValue<string>('session', '') <> FSession then Exit;
        Cmd := Obj.GetValue<string>('action', '');
        Value := Obj.GetValue<string>('value', '');
      finally
        Msg.Free;
      end;
      if Cmd = 'wait' then
      begin
        if FReady then QueueFailure('[G05] Страница была закрыта.')
        else FStage := '[G03-DOM] В документе нет разметки Glass 3';
        Exit;
      end;
      if Cmd = 'init' then
      begin
        if FReady or FBooting or FSending then
          QueueFailure('[G05] Потеряно состояние интерфейса.')
        else BootPage;
        Exit;
      end;
      if Cmd = 'bootError' then
      begin
        QueueFailure('[G03-JS] ' + Copy(Value, 1, 240));
        Exit;
      end;
      if Cmd = 'inputError' then
      begin
        QueueFailure('[G06] Обработка нажатия. ' + Copy(Value, 1, 190));
        Exit;
      end;
      if Cmd = 'error' then
      begin
        QueueFailure('[G04] ' + Copy(Value, 1, 240));
        Exit;
      end;
      if Cmd = 'shown' then
      begin
        if not FSending then Exit;
        FSending := False;
        FTimeout.Enabled := False;
        if not FReady and FEdge.CanFocus and Application.Active then FEdge.SetFocus;
        FReady := True;
        Exit;
      end;
      if Cmd = 'ready' then
      begin
        if not FBooting then Exit;
        FBooting := False;
        SendCatalog;
        Exit;
      end;
      if not FReady then Exit;
      if (Cmd = 'classic') or (Cmd = 'about') then
      begin
        FCommand(Cmd, 0);
        Exit;
      end;
      if (Cmd = 'report') or (Cmd = 'csv') or (Cmd = 'xlsx') or (Cmd = 'txt') then
      begin
        Output(Cmd, Value);
        Exit;
      end;
      ID := 0;
      if (Cmd = 'edit') or (Cmd = 'delete') then
      begin
        if not TryStrToInt(Value, ID) or not FAllowed.ContainsKey(ID) then Exit;
      end
      else if (Cmd <> 'add') and (Cmd <> 'reset') then Exit;
      FCommand(Cmd, ID);
      if Visible then SendCatalog;
    except
      on E: Exception do
      begin
        if FFailure = '' then FFailure := FStage + '. ' + E.Message;
        FCommand('classic', 0);
        MessageDlg('Cinema Glass. ' + FFailure, mtWarning, [mbOK], 0);
      end;
    end;
  finally
    FBusy := False;
  end;
end;

// Берём имя из Access. Сайт не передаёт пути к файлам.
function TGlassView.ShortPoster(const Name: string): string;
var
  Pic: TPicture;
  Bitmap: TBitmap;
  JPG: TJPEGImage;
  Buf: TMemoryStream;
  Bytes: TBytes;
  Scale: Double;
begin
  Result := '';
  Pic := TPicture.Create;
  try
    if TPosterService.Preview(FPhotoFolder, Name, Pic) <> '' then Exit;
    Bitmap := TBitmap.Create;
    try
      Scale := Min(1.0, 560.0 / Max(Pic.Width, Pic.Height));
      Bitmap.PixelFormat := pf24bit;
      Bitmap.SetSize(Max(1, Integer(Round(Pic.Width * Scale))), Max(1, Integer(Round(Pic.Height * Scale))));
      SetStretchBltMode(Bitmap.Canvas.Handle, HALFTONE);
      Bitmap.Canvas.StretchDraw(Rect(0, 0, Bitmap.Width, Bitmap.Height), Pic.Graphic);
      JPG := TJPEGImage.Create;
      try
        JPG.Assign(Bitmap);
        JPG.CompressionQuality := 82;
        JPG.Compress;
        Buf := TMemoryStream.Create;
        try
          JPG.SaveToStream(Buf);
          SetLength(Bytes, Buf.Size);
          Buf.Position := 0;
          Buf.ReadBuffer(Bytes[0], Length(Bytes));
          Result := 'data:image/jpeg;base64,' + Encode64(Bytes);
        finally
          Buf.Free;
        end;
      finally
        JPG.Free;
      end;
    finally
      Bitmap.Free;
    end;
  finally
    Pic.Free;
  end;
end;

procedure TGlassView.SendCatalog;
var
  Rows: TDataSet;
  Mark: TBookmark;
  Root, Item: TJSONObject;
  Films, Genres: TJSONArray;
  Names: TStringList;
  N, ID: Integer;
  Payload: string;
begin
  Arm('[G04] Подготовка списка и постеров');
  FSending := True;
  Rows := FGetSource();
  FAllowed.Clear;
  Root := TJSONObject.Create;
  try
    Root.AddPair('total', TJSONNumber.Create(dmCinema.tblFilms.RecordCount));
    Genres := TJSONArray.Create;
    Root.AddPair('genres', Genres);
    Names := TStringList.Create;
    try
      dmCinema.GenreChoices(Names);
      for N := 0 to Names.Count - 1 do Genres.Add(Names[N]);
    finally
      Names.Free;
    end;
    Films := TJSONArray.Create;
    Root.AddPair('films', Films);
    if not Rows.IsEmpty then
    begin
      Mark := Rows.Bookmark;
      Rows.DisableControls;
      try
        Rows.First;
        while not Rows.Eof do
        begin
          ID := Rows.FieldByName('id').AsInteger;
          FAllowed.AddOrSetValue(ID, True);
          Item := TJSONObject.Create;
          Films.AddElement(Item);
          Item.AddPair('id', TJSONNumber.Create(ID));
          Item.AddPair('title', Rows.FieldByName('title').AsString);
          Item.AddPair('director', Rows.FieldByName('director').AsString);
          Item.AddPair('genre', Rows.FieldByName('genre_text').AsString);
          Item.AddPair('year', TJSONNumber.Create(Rows.FieldByName('release_year').AsInteger));
          Item.AddPair('duration', TJSONNumber.Create(Rows.FieldByName('duration_min').AsInteger));
          if Rows.FieldByName('rating').IsNull then Item.AddPair('rating', TJSONNull.Create)
          else Item.AddPair('rating', TJSONNumber.Create(Rows.FieldByName('rating').AsFloat));
          Item.AddPair('country', Rows.FieldByName('country').AsString);
          Item.AddPair('description', Rows.FieldByName('film_description').AsString);
          Item.AddPair('format', Rows.FieldByName('film_format').AsString);
          Item.AddPair('age', Rows.FieldByName('age_category').AsString);
          Item.AddPair('fav', TJSONBool.Create(Rows.FieldByName('is_favorite').AsBoolean));
          Item.AddPair('poster', ShortPoster(Rows.FieldByName('photo').AsString));
          Rows.Next;
        end;
      finally
        try
          if Rows.BookmarkValid(Mark) then Rows.Bookmark := Mark;
        finally
          Rows.FreeBookmark(Mark);
          Rows.EnableControls;
        end;
      end;
    end;
    Payload := Encode64(TEncoding.UTF8.GetBytes(Root.ToJSON));
    // Данные фильма не подставляются в исходный код JavaScript.
    Arm('[G04] Отображение каталога');
    FInFlight := True;
    FEdge.ExecuteScript('(()=>{const session="' + FSession + '";try{' +
      'const ui=window.__cinemaGlass4;' +
      'if(!ui||ui.session!==session)throw Error("Сеанс каталога завершён");' +
      'ui.receive({type:"data",data:' +
      'JSON.parse(new TextDecoder().decode(Uint8Array.from(atob("' + Payload +
      '"),c=>c.charCodeAt(0))))});return {session,action:"shown"}' +
      '}catch(e){return {session,action:"error",value:String(e).slice(0,180)}}})()');
  finally
    Root.Free;
  end;
end;

// Для отчёта допустимы только числовые ключи текущей выборки.
// Текст запроса и путь сохранения определяет приложение Delphi.
procedure TGlassView.Output(const Kind, IdList: string);
var
  Rows: TADOQuery;
  S, IDs, Folder: string;
  ID, Count: Integer;
begin
  if IdList = '' then Exit;
  IDs := '';
  Count := 0;
  for S in IdList.Split([',']) do
  begin
    if not TryStrToInt(S, ID) or not FAllowed.ContainsKey(ID) then
      raise Exception.Create('Обновите список фильмов перед выгрузкой.');
    if IDs <> '' then IDs := IDs + ',';
    IDs := IDs + IntToStr(ID);
    Inc(Count);
  end;
  Rows := TADOQuery.Create(nil);
  try
    Rows.Connection := dmCinema.conCinema;
    Rows.CursorLocation := clUseClient;
    Rows.CursorType := ctStatic;
    Rows.LockType := ltReadOnly;
    Rows.SQL.Text := 'SELECT F.*, G.[genre_name] AS [genre_text] FROM [Films] AS F ' +
      'LEFT JOIN [Genres] AS G ON F.[genre_id]=G.[id] WHERE F.[id] IN (' + IDs +
      ') ORDER BY F.[id]';
    Rows.Open;
    if Rows.RecordCount <> Count then
      raise Exception.Create('Список изменился. Повторите выборку.');
    Folder := ExtractFileDir(ExtractFileDir(dmCinema.DefaultPath)) + '\Report';
    if Kind = 'report' then TReportService.ShowCatalog(Rows, Folder)
    else if Kind = 'csv' then TExportService.ExportCatalog(Rows, Folder, efCSV)
    else if Kind = 'xlsx' then TExportService.ExportCatalog(Rows, Folder, efExcel)
    else if Kind = 'txt' then TExportService.ExportCatalog(Rows, Folder, efText);
  finally
    Rows.Free;
  end;
end;

end.
