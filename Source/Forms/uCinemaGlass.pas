unit uCinemaGlass;

interface

uses
  uTrailerServer, System.SysUtils, System.Classes, System.Types, System.Generics.Collections, System.JSON, Data.DB,
  Vcl.Controls, Vcl.ExtCtrls, Vcl.Graphics, Vcl.Edge, Winapi.Windows;

type
  TPracticeHandler = function(const Op: string; Args: TJSONObject): string of object;
  TGlassSource = function: TDataSet of object;
  TGlassAction = procedure(const Command: string; FilmID: Integer) of object;

  TGlassView = class(TPanel)
  private
    FPractice: TPracticeHandler;
    FStudyPath, FSqlCSV: string;
    FClips: TTrailerServer;
    FPicked: TMemoryStream;
    FPickedName, FVideoPath, FVideoToken: string;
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
    procedure ClearPicked;
    procedure EditorReply(const Kind, Detail, Token: string);
    procedure RunGlassQuery(const Payload: string);
    procedure ExportGlassQuery;
    procedure PickVideo;
    procedure PickForEditor;
    procedure SaveEditor(const Payload: string);
    function SmallPicture(Pic: TPicture): string;
    procedure HandleGenre(const Payload: string);
    procedure ReadGenreInfo(Root: TJSONObject);
    procedure SendCatalog(SavedID: Integer = 0; const GenreResult: string = '');
    procedure Output(const Kind, IdList: string);
    function ShortPoster(const Name: string): string;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure Start(const Folder: string; Provider: TGlassSource; Command: TGlassAction);
    procedure RunOutput(const Kind: string);
    procedure Resume;
    procedure Pause;
    property PracticeHandler: TPracticeHandler read FPractice write FPractice;
    property StudyPath: string read FStudyPath write FStudyPath;
  end;

implementation

uses
  Winapi.ShellAPI, uTrailerService, uAbout, System.RegularExpressions, uQueries, System.IOUtils, System.NetEncoding, System.Math, Winapi.ActiveX,
  Data.Win.ADODB, Vcl.Forms, Vcl.Imaging.jpeg, Vcl.Dialogs, Vcl.ExtDlgs, uFilmCard,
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
  ClearPicked;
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
  FClips.Free;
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
    raise Exception.Create('Рядом с Practice.exe нет WebView2Loader.dll x64. Запустите Setup-Glass.cmd.');
  HtmlFile := ExtractFileDir(ExtractFileDir(dmCinema.DefaultPath)) + '\UI\Cinema.html';
  if not FileExists(HtmlFile) then
    raise Exception.Create('Не найден файл ' + HtmlFile);
  if CreateGUID(Token) <> 0 then raise Exception.Create('Не удалось открыть сеанс Cinema.');
  FSession := GUIDToString(Token);
  FHTML := TFile.ReadAllText(HtmlFile, TEncoding.UTF8);
  if (Pos('data-cinema="glass-4"', FHTML) = 0) or (Pos('@SESSION@', FHTML) = 0) then
    raise Exception.Create('[G00] Замените UI\Cinema.html файлом из комплекта Cinema Studio.');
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
  if Assigned(FEdge) then FEdge.Visible := False;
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
  if Assigned(FEdge) then FEdge.Visible := True;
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

function GlassPrefsFile: string;
var
  Folder: string;
begin
  Folder := System.SysUtils.GetEnvironmentVariable('LOCALAPPDATA');
  if Folder = '' then raise Exception.Create('Папка профиля Windows недоступна.');
  Result := TPath.Combine(Folder, 'CinemaGlass\settings.json');
end;

function LoadGlassPrefs: string;
var
  Path: string;
begin
  Result := '';
  try
    Path := GlassPrefsFile;
    if FileExists(Path) then
        Result := TFile.ReadAllText(Path, TEncoding.UTF8);
  except
    Result := '';
  end;
end;

procedure WriteGlassPrefs(const Text: string);
var
  Path: string;
  Data: TJSONValue;
begin
  if Length(Text) > 512 then raise Exception.Create('Слишком длинные настройки.');
  Data := TJSONObject.ParseJSONValue(Text);
  try
    if not (Data is TJSONObject) then raise Exception.Create('Неверный формат настроек.');
  finally
    Data.Free;
  end;
  Path := GlassPrefsFile;
  ForceDirectories(ExtractFilePath(Path));
  TFile.WriteAllText(Path, Text, TEncoding.UTF8);
end;

procedure TGlassView.DispatchRequest(Sender: TObject);
var
  Msg: TJSONValue;
  Obj: TJSONObject;
  Cmd, Value, Raw: string;
  ID, GenreIndex: Integer;
  Choices: TStringList;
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
        else FStage := '[G03-DOM] В документе нет разметки Cinema Studio';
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
      if Cmd = 'savePrefs' then
      begin
        try
          WriteGlassPrefs(Value);
          EditorReply('prefsOK', Value, '');
        except
          on E: Exception do EditorReply('prefsError', E.Message, '');
        end;
        Exit;
      end;
      if Cmd = 'practice' then
      begin
        try
          if not Assigned(FPractice) then raise Exception.Create('Практика недоступна.');
          Msg := TJSONObject.ParseJSONValue(Value);
          try
            if not (Msg is TJSONObject) then raise Exception.Create('Проверь введённые данные.');
            Obj := TJSONObject(Msg);
            EditorReply('oopResult', FPractice(Obj.GetValue<string>('op', ''), Obj), '');
          finally
            Msg.Free;
          end;
        except
          on E: Exception do EditorReply('oopError', E.Message, '');
        end;
        Exit;
      end;
      if (Cmd = 'runQuery') or (Cmd = 'queryCSV') then
      begin
        try
          if Cmd = 'runQuery' then RunGlassQuery(Value)
          else ExportGlassQuery;
        except
          on E: Exception do
            if Cmd = 'queryCSV' then EditorReply('sqlNotice', E.Message, '')
            else EditorReply('sqlError', E.Message, '');
        end;
        Exit;
      end;
      if Cmd = 'changeGenre' then
      begin
        HandleGenre(Value);
        Exit;
      end;
      if Cmd = 'refreshGenres' then
      begin
        FCommand('genresChanged', 0);
        if Visible then SendCatalog(0, 'refresh');
        Exit;
      end;
      if Cmd = 'clearPicked' then
      begin
        ClearPicked;
        Exit;
      end;
      if Cmd = 'watchYT' then
      begin
        if TRegEx.IsMatch(Value, '^[a-zA-Z0-9_-]{11}\z') then
          if NativeInt(ShellExecute(0, 'open', PChar('https://www.youtube.com/watch?v=' + Value),
            nil, nil, SW_SHOWNORMAL)) <= 32 then
            ShowMessage('Не удалось открыть браузер.');
        Exit;
      end;
      if Cmd = 'pickVideo' then
      begin
        try
          PickVideo;
        except
          on E: Exception do EditorReply('error', E.Message, '');
        end;
        Exit;
      end;
      if Cmd = 'clearVideo' then
      begin
        FVideoPath := '';
        FVideoToken := '';
        Exit;
      end;
      if Cmd = 'pickPoster' then
      begin
        try
          PickForEditor;
        except
          on E: Exception do EditorReply('error', E.Message, '');
        end;
        Exit;
      end;
      if Cmd = 'saveFilm' then
      begin
        SaveEditor(Value);
        Exit;
      end;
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
      if Cmd = 'addInGenre' then
      begin
        // Идентификаторы Access могут иметь пропуски. Берём ключ из
        // справочника, не доверяя индексу плитки после сортировки.
        Choices := TStringList.Create;
        try
          Choices.CaseSensitive := True;
          dmCinema.GenreChoices(Choices);
          GenreIndex := Choices.IndexOf(Value);
          if GenreIndex >= 0 then
            ID := Integer(NativeInt(Choices.Objects[GenreIndex]));
        finally
          Choices.Free;
        end;
        if ID <= 0 then
        begin
          MessageDlg('Жанр не найден. Обновите список жанров.', mtWarning, [mbOK], 0);
          Exit;
        end;
      end
      else if (Cmd = 'edit') or (Cmd = 'delete') then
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
        MessageDlg('Cinema Studio. ' + FFailure, mtWarning, [mbOK], 0);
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
begin
  Result := '';
  Pic := TPicture.Create;
  try
    if TPosterService.Preview(FPhotoFolder, Name, Pic) = '' then
      Result := SmallPicture(Pic);
  finally
    Pic.Free;
  end;
end;

function TGlassView.SmallPicture(Pic: TPicture): string;
var
  Bitmap: Vcl.Graphics.TBitmap;
  JPG: TJPEGImage;
  Buf: TMemoryStream;
  Bytes: TBytes;
  Scale: Double;
begin
  Bitmap := Vcl.Graphics.TBitmap.Create;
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
end;

// Возвращаем результат выбора или ошибку прямо в открытую карточку.
procedure TGlassView.EditorReply(const Kind, Detail, Token: string);
var
  Reply: TJSONObject;
  Encoded: string;
begin
  Reply := TJSONObject.Create;
  try
    Reply.AddPair('type', 'editor');
    Reply.AddPair('kind', Kind);
    Reply.AddPair('detail', Detail);
    Reply.AddPair('token', Token);
    Encoded := Encode64(TEncoding.UTF8.GetBytes(Reply.ToJSON));
  finally
    Reply.Free;
  end;
  Arm('[G07] Обновление карточки');
  FSending := True;
  FInFlight := True;
  FEdge.ExecuteScript('(()=>{const session="' + FSession + '";try{' +
    'const ui=window.__cinemaGlass4;' +
    'if(!ui||ui.session!==session)throw Error("Сеанс закрыт");' +
    'ui.receive(JSON.parse(new TextDecoder().decode(Uint8Array.from(atob("' +
    Encoded + '"),c=>c.charCodeAt(0)))));return {session,action:"shown"}' +
    '}catch(e){return {session,action:"error",value:String(e).slice(0,180)}}})()');
end;

procedure TGlassView.ClearPicked;
begin
  FreeAndNil(FPicked);
  FPickedName := '';
end;

// Разрешаем учебное подмножество Access SQL. Строковые литералы в одинарных
// кавычках убираются только из проверяемой копии, не из команды ADO.
function StudySelect(const Text: string): string;
var
  Mask, WordText: string;
  M: TMatch;
begin
  Result := Trim(Text);
  if Result.EndsWith(';') then
    Result := Trim(Copy(Result, 1, Length(Result) - 1));
  if (Length(Result) > 6000) or not TRegEx.IsMatch(Result, '(?i)^SELECT\s') then
    raise Exception.Create('Нужен один SELECT длиной до 6000 символов.');
  Mask := TRegEx.Replace(Result, '''(?:''''|[^''])*''', '0');
  if TRegEx.IsMatch(Mask, '[^a-zA-Zа-яА-ЯёЁ0-9_\s.,()+*/=<>\[\]!-]|--|/\*|\*/') or
     TRegEx.IsMatch(Mask, '(?i)\b(INTO|UPDATE|DELETE|INSERT|ALTER|EXEC|EXECUTE|CREATE|DROP|UNION|IN|TRANSFORM|PARAMETERS|PROCEDURE|WITH|TABLE|DATABASE|OPENROWSET|OPENDATASOURCE)\b') then
    raise Exception.Create('Разрешён один SELECT без изменения данных, IN и внешних источников. Строки заключай в одинарные кавычки.');
  Mask := TRegEx.Replace(Mask, '\[([a-zA-Zа-яА-ЯёЁ0-9_ ]+)\]', '$1');
  if TRegEx.IsMatch(Mask, '[\[\]!]') or
     not TRegEx.IsMatch(Mask, '(?i)\bFROM\s+(Films|Genres)\b') or
     TRegEx.IsMatch(Mask, '(?i)\b(?:FROM|JOIN)\s+(?!(?:Films|Genres)\b)\S') then
    raise Exception.Create('Используй таблицы Films и Genres. Для связи укажи JOIN.');
  for M in TRegEx.Matches(Mask, '([a-zA-Zа-яА-ЯёЁ_][a-zA-Zа-яА-ЯёЁ_0-9]*)\s*\(') do
  begin
    WordText := UpperCase(M.Groups[1].Value);
    if Pos(' ' + WordText + ' ', ' COUNT AVG SUM MIN MAX LEN TRIM ROUND ABS UCASE LCASE YEAR SELECT WHERE AND OR NOT HAVING ON BY DISTINCT ') = 0 then
      raise Exception.Create('В учебном режиме недоступна функция ' + WordText + '.');
  end;
end;

function QueryCSVCell(const Text: string): string;
var
  S, Check: string;
begin
  S := Text;
  Check := TrimLeft(S);
  if Check <> '' then
    if CharInSet(Check[1], ['=', '+', '-', '@']) then S := '''' + S;
  Result := '"' + StringReplace(S, '"', '""', [rfReplaceAll]) + '"';
end;

procedure TGlassView.RunGlassQuery(const Payload: string);
var
  Value: TJSONValue;
  Request, Root: TJSONObject;
  Cols, Rows, Row: TJSONArray;
  Study: TADOConnection;
  Q: TADOQuery;
  Kind, Statement, Cell, Encoded: string;
  Number, I: Integer;
  T0: UInt64;
  CSV: TStringBuilder;
  Field: TField;
begin
  FSqlCSV := '';
  Value := TJSONObject.ParseJSONValue(Payload);
  Q := nil;
  Study := nil;
  CSV := nil;
  Root := nil;
  try
    if not (Value is TJSONObject) then raise Exception.Create('Проверь параметры запроса.');
    Request := TJSONObject(Value);
    Kind := Request.GetValue<string>('source', '');
    Q := TADOQuery.Create(nil);
    if Kind = 'catalog' then
    begin
      // Браузер передаёт номер и параметры. Сам SQL берём только из uQueries.
      Number := Request.GetValue<Integer>('id', 0);
      Q.Connection := dmCinema.conCinema;
      if Number in [1..12] then
        TQueryManager.PrepareReport(Q, Number, Request.GetValue<string>('genre', ''),
          Request.GetValue<string>('score', ''), Request.GetValue<string>('yearA', ''),
          Request.GetValue<string>('yearB', ''))
      else if Number in [13..17] then
        Q.SQL.Text := TQueryManager.QueryText(Number - 13)
      else
        raise Exception.Create('Выбери запрос из библиотеки.');
    end
    else if Kind = 'study' then
    begin
      Statement := StudySelect(Request.GetValue<string>('text', ''));
      if not FileExists(FStudyPath) then
        raise Exception.Create('Учебная копия не найдена. Ожидаемый файл — ' + FStudyPath);
      Study := TADOConnection.Create(nil);
      Study.LoginPrompt := False;
      Study.ConnectionString := 'Provider=' + dmCinema.conCinema.Provider +
        ';Data Source="' + FStudyPath + '";Mode=Read;Persist Security Info=False;';
      Study.Mode := cmRead;
      Study.Open;
      Q.Connection := Study;
      Q.ParamCheck := False;
      Q.SQL.Text := Statement;
    end
    else
      raise Exception.Create('Неизвестный источник данных.');
    Q.LockType := ltReadOnly;
    Q.CursorLocation := clUseClient;
    Q.CursorType := ctStatic;
    Q.CommandTimeout := 12;
    Q.MaxRecords := 2001;
    T0 := GetTickCount64;
    Q.Open;
    Root := TJSONObject.Create;
    Cols := TJSONArray.Create;
    Root.AddPair('columns', Cols);
    Rows := TJSONArray.Create;
    Root.AddPair('rows', Rows);
    CSV := TStringBuilder.Create;
    for I := 0 to Q.FieldCount - 1 do
    begin
      Cols.Add(Q.Fields[I].FieldName);
      if I > 0 then CSV.Append(';');
      CSV.Append(QueryCSVCell(Q.Fields[I].FieldName));
    end;
    CSV.AppendLine;
    while not Q.Eof do
    begin
      if Rows.Count >= 2000 then
        raise Exception.Create('Больше 2000 строк. Уточни WHERE или добавь TOP.');
      Row := TJSONArray.Create;
      Rows.AddElement(Row);
      for I := 0 to Q.FieldCount - 1 do
      begin
        Field := Q.Fields[I];
        if I > 0 then CSV.Append(';');
        if Field.IsNull then
          Row.AddElement(TJSONNull.Create)
        else
        begin
          Cell := Field.AsString;
          if (Kind = 'catalog') and (Field.DataType in [ftFloat, ftSingle, ftExtended]) then
            Cell := FormatFloat('0.0', Field.AsFloat);
          Row.Add(Cell);
          CSV.Append(QueryCSVCell(Cell));
        end;
      end;
      CSV.AppendLine;
      if CSV.Length > 900000 then
        raise Exception.Create('Большой объём данных. Выбери меньше полей или строк.');
      Q.Next;
    end;
    Root.AddPair('ms', TJSONNumber.Create(Int64(GetTickCount64 - T0)));
    Encoded := Root.ToJSON;
    FSqlCSV := CSV.ToString;
  finally
    CSV.Free;
    Root.Free;
    Q.Free;
    Study.Free;
    Value.Free;
  end;
  EditorReply('sqlResult', Encoded, '');
end;

procedure TGlassView.ExportGlassQuery;
var
  Save: TSaveDialog;
  Msg: string;
begin
  if FSqlCSV = '' then raise Exception.Create('Сначала выполни запрос.');
  Save := TSaveDialog.Create(nil);
  try
    Save.Title := 'Экспорт результата SQL';
    Save.Filter := 'Файл CSV (*.csv)|*.csv';
    Save.DefaultExt := 'csv';
    Save.FileName := 'Cinema-SQL-' + FormatDateTime('yyyymmdd-hhnnss', Now) + '.csv';
    Save.Options := [ofOverwritePrompt, ofPathMustExist, ofNoChangeDir];
    Msg := 'Экспорт отменён';
    if Save.Execute then
    begin
      if not SameText(ExtractFileExt(Save.FileName), '.csv') then
        raise Exception.Create('Сохрани результат с расширением .csv');
      TFile.WriteAllText(Save.FileName, FSqlCSV, TEncoding.UTF8);
      Msg := 'Сохранено в ' + Save.FileName;
    end;
  finally
    Save.Free;
  end;
  EditorReply('sqlNotice', Msg, '');
end;

procedure TGlassView.PickVideo;
var
  Pick: TOpenDialog;
  ID: TGUID;
begin
  Pick := TOpenDialog.Create(nil);
  try
    Pick.Title := 'Выберите трейлер';
    Pick.Filter := 'Видео MP4 (*.mp4)|*.mp4';
    Pick.Options := [ofFileMustExist, ofPathMustExist, ofNoChangeDir];
    if not Pick.Execute then
    begin
      EditorReply('cancel', '', '');
      Exit;
    end;
    if not SameText(ExtractFileExt(Pick.FileName), '.mp4') then
      raise Exception.Create('Выберите файл MP4.');
    if CreateGUID(ID) <> 0 then raise Exception.Create('Не удалось выбрать файл.');
    FVideoPath := Pick.FileName;
    FVideoToken := GUIDToString(ID);
    EditorReply('video', ExtractFileName(FVideoPath), FVideoToken);
  finally
    Pick.Free;
  end;
end;

procedure TGlassView.PickForEditor;
var
  Picker: TOpenPictureDialog;
  Pic: TPicture;
  Buf: TMemoryStream;
  NewName, Thumbnail: string;
begin
  Picker := TOpenPictureDialog.Create(nil);
  try
    Picker.Title := 'Выберите постер фильма';
    Picker.Filter := 'Постеры (*.jpg, *.jpeg, *.png)|*.jpg;*.jpeg;*.png';
    Picker.Options := [ofFileMustExist, ofPathMustExist, ofNoChangeDir, ofEnableSizing];
    if not Picker.Execute then
    begin
      EditorReply('cancel', '', '');
      Exit;
    end;
    Pic := TPicture.Create;
    try
      Buf := TMemoryStream.Create;
      try
        NewName := TPosterService.NewName(Picker.FileName);
        TPosterService.ReadPicture(Picker.FileName, Buf, Pic);
        Thumbnail := SmallPicture(Pic);
        ClearPicked;
        FPickedName := NewName;
        FPicked := Buf;
        Buf := nil;
      finally
        Buf.Free;
      end;
    finally
      Pic.Free;
    end;
  finally
    Picker.Free;
  end;
  EditorReply('poster', Thumbnail, FPickedName);
end;

procedure TGlassView.SaveEditor(const Payload: string);
var
  Data: TJSONValue;
  Obj: TJSONObject;
  ID: Integer;
begin
  try
    Data := TJSONObject.ParseJSONValue(Payload);
    try
      if not (Data is TJSONObject) then raise Exception.Create('Проверьте поля карточки.');
      Obj := TJSONObject(Data);
      ID := Obj.GetValue<Integer>('id', -1);
      if (ID < 0) or ((ID <> 0) and not FAllowed.ContainsKey(ID)) then
        raise Exception.Create('Фильм отсутствует в текущей выборке.');
      if Obj.GetValue<string>('videoMode', 'keep') = 'replace' then
        if (FVideoToken = '') or (Obj.GetValue<string>('videoToken', '') <> FVideoToken) then
          raise Exception.Create('Выберите файл трейлера повторно.');
      ID := TfrmFilmCard.SaveGlass(ID, Obj, FPhotoFolder, FPickedName, FPicked, FVideoPath);
      FVideoPath := '';
      FVideoToken := '';
    finally
      Data.Free;
    end;
  except
    on E: Exception do
    begin
      EditorReply('error', E.Message, '');
      Exit;
    end;
  end;
  // Ошибка повторной загрузки после успешного Post не должна предлагать
  // повторно вставить фильм.
  ClearPicked;
  FCommand('glassSaved', ID);
  if Visible then SendCatalog(ID);
end;

// Количество фильмов для защиты от удаления берём по всей базе.
// В плитках сохраняется прежний подсчёт по текущей выборке.
procedure TGlassView.ReadGenreInfo(Root: TJSONObject);
var
  Q: TADOQuery;
  Entries: TJSONArray;
  Entry: TJSONObject;
begin
  Entries := TJSONArray.Create;
  Root.AddPair('genreInfo', Entries);
  Q := TADOQuery.Create(nil);
  try
    Q.Connection := dmCinema.conCinema;
    Q.SQL.Text := 'SELECT G.[id], G.[genre_name], Count(F.[id]) AS [film_total] ' +
      'FROM [Genres] AS G LEFT JOIN [Films] AS F ON G.[id] = F.[genre_id] ' +
      'GROUP BY G.[id], G.[genre_name] ORDER BY G.[genre_name]';
    Q.Open;
    while not Q.Eof do
    begin
      Entry := TJSONObject.Create;
      Entries.AddElement(Entry);
      Entry.AddPair('id', TJSONNumber.Create(Q.FieldByName('id').AsInteger));
      Entry.AddPair('name', Q.FieldByName('genre_name').AsString);
      Entry.AddPair('count', TJSONNumber.Create(Q.FieldByName('film_total').AsInteger));
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

procedure TGlassView.HandleGenre(const Payload: string);
var
  Data: TJSONValue;
  Obj: TJSONObject;
  Operation, OldName, NewName: string;
  ID: Integer;
  Choices: TStringList;
begin
  try
    Data := TJSONObject.ParseJSONValue(Payload);
    try
      if not (Data is TJSONObject) then raise Exception.Create('Проверьте данные жанра.');
      Obj := TJSONObject(Data);
      Operation := Obj.GetValue<string>('op', '');
      ID := Obj.GetValue<Integer>('id', -1);
      OldName := Obj.GetValue<string>('old', '');
      NewName := Obj.GetValue<string>('name', '');
      if (Operation = 'delete') and not Obj.GetValue<Boolean>('confirmed', False) then
        raise Exception.Create('Подтвердите удаление жанра.');
      if Operation <> 'create' then
      begin
        Choices := TStringList.Create;
        try
          dmCinema.GenreChoices(Choices);
          if Choices.IndexOfObject(TObject(NativeInt(ID))) < 0 then
            raise Exception.Create('Жанр отсутствует в справочнике. Обновите данные.');
        finally
          Choices.Free;
        end;
      end;
      dmCinema.ChangeGenre(Operation, ID, OldName, NewName);
    finally
      Data.Free;
    end;
  except
    on E: Exception do
    begin
      EditorReply('genreError', E.Message, '');
      Exit;
    end;
  end;
  FCommand('genresChanged', ID);
  if Visible then SendCatalog(0, Operation);
end;

procedure AddTrailerInfo(Clips: TTrailerServer; Item: TJSONObject; Rows: TDataSet; const Folder: string);
var
  LocalField, URLField: TField;
  Info: TTrailerInfo;
  Leaf, URL: string;
begin
  Leaf := '';
  URL := '';
  LocalField := Rows.FindField('trailer_file');
  URLField := Rows.FindField('trailer_url');
  if Assigned(LocalField) then Leaf := LocalField.AsString;
  if Assigned(URLField) then URL := URLField.AsString;
  Info := TTrailerService.Resolve(Folder, Leaf, URL);
  if Assigned(Clips) then
  begin
    if Info.LocalPath <> '' then Item.AddPair('clipURL', Clips.RegisterClip(Info.LocalPath));
    if Info.VideoID <> '' then Item.AddPair('youtubeFrame', Clips.RegisterClip('yt:' + Info.VideoID));
  end;
  Item.AddPair('videoFile', Leaf);
  Item.AddPair('videoURL', URL);
  Item.AddPair('videoEnabled', TJSONBool.Create(Assigned(LocalField) and Assigned(URLField)));
  Item.AddPair('trailerSource', Info.SourceName);
  Item.AddPair('trailerYouTubeID', Info.VideoID);
end;

// Большие изображения загружаются по запросу через тот же локальный сервер, что и MP4.
procedure AddArtwork(Server: TTrailerServer; Item: TJSONObject; const Folder, Photo: string; ID: Integer);
var
  Base, Candidate, Ext: string;
begin
  if not Assigned(Server) then Exit;
  Base := TPath.Combine(ExtractFileDir(ExcludeTrailingPathDelimiter(Folder)), 'Backdrops');
  Base := TPath.Combine(Base, Format('film_%.3d', [ID]));
  for Ext in TArray<string>.Create('.jpg', '.jpeg', '.webp', '.png') do
  begin
    Candidate := Base + Ext;
    if FileExists(Candidate) then
    begin
      Item.AddPair('backdrop', Server.RegisterClip(Candidate));
      Break;
    end;
  end;
  if (Photo = '') or (Photo <> ExtractFileName(Photo)) or (Pos(':', Photo) > 0) then Exit;
  Ext := LowerCase(ExtractFileExt(Photo));
  if (Ext <> '.jpg') and (Ext <> '.jpeg') and (Ext <> '.png') then Exit;
  Candidate := TPath.Combine(Folder, Photo);
  if FileExists(Candidate) then Item.AddPair('posterFull', Server.RegisterClip(Candidate));
end;

procedure TGlassView.SendCatalog(SavedID: Integer; const GenreResult: string);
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
  if not Assigned(FClips) then
  begin
    try
      FClips := TTrailerServer.Create;
    except
      on E: Exception do OutputDebugString(PChar('Cinema: ' + E.Message));
    end;
  end;
  if Assigned(FClips) then FClips.Reset;
  Root := TJSONObject.Create;
  try
    ReadGenreInfo(Root);
    Root.AddPair('genreResult', GenreResult);
    FSqlCSV := '';
    if Assigned(FPractice) then Root.AddPair('practice', FPractice('read', nil));
    Root.AddPair('appVersion', uAbout.CinemaVersion);
    Root.AddPair('preferences', LoadGlassPrefs);
    Root.AddPair('hasStudy', TJSONBool.Create(FileExists(FStudyPath)));
    Root.AddPair('canEdit', TJSONBool.Create(True));
    Root.AddPair('savedId', TJSONNumber.Create(SavedID));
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
          Item.AddPair('hasPhoto', TJSONBool.Create(Trim(Rows.FieldByName('photo').AsString) <> ''));
          Item.AddPair('created', Rows.FieldByName('created_at').AsString);
          AddTrailerInfo(FClips, Item, Rows, TPath.Combine(ExtractFileDir(ExcludeTrailingPathDelimiter(FPhotoFolder)), 'Trailers'));
          AddArtwork(FClips, Item, FPhotoFolder, Rows.FieldByName('photo').AsString, ID);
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
