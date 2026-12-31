unit uTrailerService;

interface

type
  TTrailerInfo = record
    SourceName, LocalPath, VideoID: string;
  end;

  TTrailerService = class
  public
    class function YouTubeID(const URL: string): string; static;
    class function Resolve(const Folder, FileName, URL: string): TTrailerInfo; static;
    class function ImportMP4(const Folder, SourcePath: string): string; static;
  end;

implementation

uses System.SysUtils, System.IOUtils, System.RegularExpressions;

class function TTrailerService.YouTubeID(const URL: string): string;
const
  Pattern = '(?i)^https?://(?:(?:www\.)?youtu\.be/|' +
    '(?:(?:www|m|music)\.)?youtube\.com/(?:watch\?(?:[^&#\s]*&)*v=|embed/|shorts/|live/)|' +
    '(?:www\.)?youtube-nocookie\.com/embed/)' +
    '([a-z0-9_-]{11})(?:[?&#][^\s]*)?\z';
var
  M: TMatch;
begin
  Result := '';
  if Length(URL) > 2048 then Exit;
  M := TRegEx.Match(Trim(URL), Pattern);
  if M.Success then Result := M.Groups[1].Value;
end;

class function TTrailerService.Resolve(const Folder, FileName, URL: string): TTrailerInfo;
var
  Leaf, Candidate: string;
begin
  Result.LocalPath := '';
  Result.VideoID := YouTubeID(URL);
  Result.SourceName := 'none';
  if Result.VideoID <> '' then Result.SourceName := 'youtube';
  Leaf := Trim(FileName);
  // Берём из Access только имя файла внутри Trailers.
  if (Trim(Folder) = '') or (Length(Leaf) > 255) then Exit;
  if not TRegEx.IsMatch(Leaf, '(?i)^[a-zа-яё0-9_() -][a-zа-яё0-9_(). -]*\.mp4\z') then Exit;
  if TRegEx.IsMatch(Leaf, '(?i)^(CON|PRN|AUX|NUL|COM[0-9]|LPT[0-9]) *\.') then Exit;
  Candidate := TPath.Combine(Folder, Leaf);
  if FileExists(Candidate) then
  begin
    Result.LocalPath := Candidate;
    Result.SourceName := 'local';
  end;
end;

class function TTrailerService.ImportMP4(const Folder, SourcePath: string): string;
var
  ID: TGUID;
begin
  if (Trim(Folder) = '') or not SameText(ExtractFileExt(SourcePath), '.mp4') or
     not FileExists(SourcePath) then
    raise Exception.Create('Выберите файл MP4 и папку трейлеров.');
  if CreateGUID(ID) <> 0 then raise Exception.Create('Не удалось создать имя файла.');
  Result := 'trailer_' + Copy(GUIDToString(ID), 2, 36) + '.mp4';
  ForceDirectories(Folder);
  TFile.Copy(SourcePath, TPath.Combine(Folder, Result), False);
end;

end.
