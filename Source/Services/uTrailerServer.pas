unit uTrailerServer;

interface

uses
  System.Classes, System.SysUtils, System.Generics.Collections, System.SyncObjs,
  IdHTTPServer, IdCustomHTTPServer, IdContext;

type
  TTrailerServer = class
  private
    FHTTP: TIdHTTPServer;
    FPaths: TDictionary<string,string>;
    FLock: TCriticalSection;
    FOrigin: string;
    procedure Serve(Context: TIdContext; Req: TIdHTTPRequestInfo; Resp: TIdHTTPResponseInfo);
  public
    constructor Create;
    destructor Destroy; override;
    function RegisterClip(const Path: string): string;
    procedure Reset;
  end;

implementation

uses System.RegularExpressions, System.Math, Winapi.Windows;

type
  TClipRange = class(TStream)
  private
    FFile: TFileStream;
    FStart, FLength: Int64;
  public
    constructor Create(AFile: TFileStream; First, Count: Int64);
    destructor Destroy; override;
    function Read(var Buffer; Count: Longint): Longint; override;
    function Write(const Buffer; Count: Longint): Longint; override;
    function Seek(const Offset: Int64; Origin: TSeekOrigin): Int64; override;
  end;

constructor TClipRange.Create(AFile: TFileStream; First, Count: Int64);
begin
  inherited Create;
  AFile.Position := First;
  FStart := First;
  FLength := Count;
  FFile := AFile;
end;

destructor TClipRange.Destroy;
begin
  FFile.Free;
  inherited;
end;

function TClipRange.Read(var Buffer; Count: Longint): Longint;
var
  Left: Int64;
begin
  Left := FLength - (FFile.Position - FStart);
  if Left <= 0 then Exit(0);
  if Count > Left then Count := Longint(Left);
  Result := FFile.Read(Buffer, Count);
end;

function TClipRange.Write(const Buffer; Count: Longint): Longint;
begin
  Result := 0;
  raise EStreamError.Create('Только чтение.');
end;

function TClipRange.Seek(const Offset: Int64; Origin: TSeekOrigin): Int64;
begin
  Result := Offset;
  case Origin of
    soCurrent: Inc(Result, FFile.Position - FStart);
    soEnd: Inc(Result, FLength);
  end;
  if (Result < 0) or (Result > FLength) then raise EStreamError.Create('Недопустимая позиция.');
  FFile.Position := FStart + Result;
end;

constructor TTrailerServer.Create;
begin
  inherited Create;
  FLock := TCriticalSection.Create;
  FPaths := TDictionary<string,string>.Create;
  FHTTP := TIdHTTPServer.Create(nil);
  FHTTP.OnCommandGet := Serve;
  FHTTP.DefaultPort := 0;
  with FHTTP.Bindings.Add do
  begin
    IP := '127.0.0.1';
    Port := 0;
  end;
  FHTTP.Active := True;
  FOrigin := 'http://127.0.0.1:' + IntToStr(FHTTP.Bindings[0].Port);
end;

destructor TTrailerServer.Destroy;
begin
  FHTTP.Free;
  FPaths.Free;
  FLock.Free;
  inherited;
end;

procedure TTrailerServer.Reset;
begin
  FLock.Acquire;
  try
    FPaths.Clear;
  finally
    FLock.Release;
  end;
end;

function TTrailerServer.RegisterClip(const Path: string): string;
var
  ID: TGUID;
  Key: string;
begin
  Result := '';
  if Path = '' then Exit;
  if CreateGUID(ID) <> 0 then Exit;
  Key := '/' + Copy(GUIDToString(ID), 2, 36);
  FLock.Acquire;
  try
    FPaths.Add(Key, Path);
  finally
    FLock.Release;
  end;
  Result := FOrigin + Key;
end;

procedure TTrailerServer.Serve(Context: TIdContext; Req: TIdHTTPRequestInfo; Resp: TIdHTTPResponseInfo);
var
  Path, RangeText: string;
  Clip: TFileStream;
  Size, First, Last, Suffix: Int64;
  Match: TMatch;
  Attr: Cardinal;
begin
  Resp.ResponseNo := 404;
  Resp.CloseConnection := True;
  Resp.CustomHeaders.Values['Cache-Control'] := 'no-store';
  Resp.CustomHeaders.Values['X-Content-Type-Options'] := 'nosniff';
  if not (SameText(Req.Command,'GET') or SameText(Req.Command,'HEAD')) then Exit;
  FLock.Acquire;
  try
    if not FPaths.TryGetValue(Req.Document, Path) then Exit;
  finally
    FLock.Release;
  end;
  if Path.StartsWith('yt:') then
  begin
    Path := Copy(Path, 4, 11);
    if not TRegEx.IsMatch(Path, '^[a-zA-Z0-9_-]{11}$') then Exit;
    Resp.ResponseNo := 200;
    Resp.ContentType := 'text/html';
    Resp.CustomHeaders.Values['Referrer-Policy'] := 'strict-origin-when-cross-origin';
    if Req.UnparsedParams = 'preview=1' then
    begin
      Resp.ContentText := '<!doctype html><html><body style="margin:0;background:#050911">' +
        '<div id="yt"></div><script>function fail(){parent.postMessage("cinema-failed","*")}' +
        'function onYouTubeIframeAPIReady(){new YT.Player("yt",{' +
        'width:"100%",height:"100%",host:"https://www.youtube-nocookie.com",videoId:"'+Path+'",' +
        'playerVars:{playsinline:1,origin:location.origin,rel:0},events:{' +
        'onReady:function(e){e.target.mute();e.target.playVideo()},' +
        'onStateChange:function(e){if(e.data===1)parent.postMessage("cinema-playing","*");if(e.data===0)fail()},' +
        'onError:fail,onAutoplayBlocked:fail}})}</script>' +
        '<style>html,body,#yt{width:100%;height:100%;border:0;display:block}</style>' +
        '<script src="https://www.youtube.com/iframe_api" onerror="fail()"></script></body></html>';
      Exit;
    end;
    Resp.ContentText := '<!doctype html><html><body style="margin:0;background:black">' +
      '<iframe style="position:absolute;inset:0;width:100%;height:100%;border:none" allowfullscreen '+
      'allow="autoplay; encrypted-media; fullscreen" src="https://www.youtube-nocookie.com/embed/' +
      Path + '?autoplay=1&amp;rel=0"></iframe></body></html>';
    Exit;
  end;
  Attr := GetFileAttributes(PChar(Path));
  if (Attr and FILE_ATTRIBUTE_REPARSE_POINT) <> 0 then Exit;
  if SameText(ExtractFileExt(Path), '.mp4') then Resp.ContentType := 'video/mp4'
  else if SameText(ExtractFileExt(Path), '.jpg') or SameText(ExtractFileExt(Path), '.jpeg') then Resp.ContentType := 'image/jpeg'
  else if SameText(ExtractFileExt(Path), '.png') then Resp.ContentType := 'image/png'
  else if SameText(ExtractFileExt(Path), '.webp') then Resp.ContentType := 'image/webp'
  else Exit;
  try
    Clip := TFileStream.Create(Path, fmOpenRead or fmShareDenyNone);
  except
    Exit;
  end;
  try
    Size := Clip.Size;
    if Size <= 0 then Exit;
    First := 0;
    Last := Size - 1;
    Resp.CustomHeaders.Values['Accept-Ranges'] := 'bytes';
    RangeText := Trim(Req.RawHeaders.Values['Range']);
    if RangeText <> '' then
    begin
      Resp.ResponseNo := 416;
      Resp.CustomHeaders.Values['Content-Range'] := 'bytes */' + IntToStr(Size);
      Match := TRegEx.Match(RangeText, '(?i)^bytes=([0-9]*)-([0-9]*)$');
      if not Match.Success then Exit;
      if Match.Groups[1].Value = '' then
      begin
        if not TryStrToInt64(Match.Groups[2].Value, Suffix) then Exit;
        if Suffix <= 0 then Exit;
        First := Size - Min(Size, Suffix);
      end
      else
      begin
        if not TryStrToInt64(Match.Groups[1].Value, First) then Exit;
        if Match.Groups[2].Value <> '' then
          if not TryStrToInt64(Match.Groups[2].Value, Last) then Exit;
        Last := Min(Last, Size - 1);
      end;
      if (First < 0) or (First > Last) then Exit;
      Resp.CustomHeaders.Values['Content-Range'] := 'bytes ' + IntToStr(First) + '-' +
        IntToStr(Last) + '/' + IntToStr(Size);
      Resp.ResponseNo := 206;
    end
    else Resp.ResponseNo := 200;
    Resp.ContentLength := Last - First + 1;
    if SameText(Req.Command,'HEAD') then Exit;
    Resp.FreeContentStream := True;
    Resp.ContentStream := TClipRange.Create(Clip, First, Last - First + 1);
    Clip := nil;
  finally
    Clip.Free;
  end;
end;

end.
