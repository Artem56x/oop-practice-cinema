program TrailerCheck;
{$APPTYPE CONSOLE}
uses System.SysUtils, System.IOUtils,
  uTrailerService in '..\Source\Services\uTrailerService.pas';

const Link = 'https://youtu.be/Ab_cd-12345?t=12';
procedure Check(OK: Boolean; const Name: string);
begin
  if not OK then raise Exception.Create('FAIL: ' + Name);
  Writeln('OK: ', Name);
end;

var
  Folder, Temp, Imported: string;
  Info: TTrailerInfo;
  ID: TGUID;
begin
  try
    if CreateGUID(ID) <> 0 then raise Exception.Create('GUID error');
    Folder := TPath.Combine(TPath.GetTempPath, GUIDToString(ID));
    if not CreateDir(Folder) then raise Exception.Create('Temp directory error');
    try
      Temp := TPath.Combine(Folder, 'test.mp4');
      TFile.WriteAllText(Temp, 'Test fixture, not a playable video');
      Info := TTrailerService.Resolve(Folder, '', '');
      Check(Info.SourceName = 'none', 'Empty');
      Info := TTrailerService.Resolve(Folder, 'missing.mp4', Link);
      Check(Info.SourceName = 'youtube', 'Missing MP4');
      Check(Info.VideoID = 'Ab_cd-12345', 'Short URL');
      Check(TTrailerService.YouTubeID('https://www.youtube.com/watch?x=1&v=Ab_cd-12345') = Info.VideoID, 'Watch URL');
      Check(TTrailerService.YouTubeID('https://youtube.com.example.org/watch?v=Ab_cd-12345') = '', 'Wrong host');
      Info := TTrailerService.Resolve(Folder, '.\test.mp4', '');
      Check(Info.SourceName = 'none', 'Path rejected');
      Imported := TTrailerService.ImportMP4(Folder, Temp);
      Info := TTrailerService.Resolve(Folder, Imported, Link);
      Check((Info.SourceName = 'local') and (Info.VideoID <> ''), 'Local priority');
      Check(TFile.ReadAllText(Info.LocalPath) = TFile.ReadAllText(Temp), 'Copy');
    finally
      TDirectory.Delete(Folder, True);
    end;
  except
    on E: Exception do
    begin
      Writeln(E.Message);
      ExitCode := 1;
    end;
  end;
  Writeln('Press Enter');
  Readln;
end.
