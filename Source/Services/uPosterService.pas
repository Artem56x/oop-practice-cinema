unit uPosterService;

interface

uses
  System.Classes, Vcl.Graphics;

type
  TPosterService = class
  public
    class function NewName(const SourceName: string): string; static;
    class procedure ReadPicture(const FileName: string; Bytes: TMemoryStream;
      Picture: TPicture); static;
    class function Preview(const Folder, Name: string; Picture: TPicture): string; static;
    class function Store(const Folder, Name: string; Bytes: TMemoryStream): string; static;
  end;

implementation

uses
  System.SysUtils, Winapi.Windows, Vcl.Imaging.jpeg, Vcl.Imaging.pngimage;

function ImageExtension(const FileName: string): string;
begin
  Result := LowerCase(ExtractFileExt(FileName));
  if Result = '.jpeg' then Result := '.jpg';
  if (Result <> '.jpg') and (Result <> '.png') then
    raise Exception.Create('Выберите JPG, JPEG или PNG.');
end;

class function TPosterService.NewName(const SourceName: string): string;
var
  ID: TGUID;
begin
  if CreateGUID(ID) <> 0 then
    raise Exception.Create('Не удалось подготовить имя постера.');
  Result := 'film_' + Copy(GUIDToString(ID), 2, 36) + ImageExtension(SourceName);
end;

// Сохраняем именно те байты, которые пользователь увидел при выборе.
class procedure TPosterService.ReadPicture(const FileName: string;
  Bytes: TMemoryStream; Picture: TPicture);
var
  Source: TFileStream;
  Graphic: TGraphic;
  Ext: string;
begin
  Ext := ImageExtension(FileName);
  Source := TFileStream.Create(FileName, fmOpenRead or fmShareDenyWrite);
  try
    if (Source.Size = 0) or (Source.Size > 20 * 1024 * 1024) then
      raise Exception.Create('Файл пуст или превышает 20 МБ.');
    Bytes.Clear;
    Bytes.CopyFrom(Source, Source.Size);
    Bytes.Position := 0;
  finally
    Source.Free;
  end;
  if Ext = '.png' then Graphic := TPngImage.Create
  else Graphic := TJPEGImage.Create;
  try
    Graphic.LoadFromStream(Bytes);
    if (Graphic.Width <= 0) or (Graphic.Height <= 0) or
       (Int64(Graphic.Width) * Graphic.Height > 24000000) then
      raise Exception.Create('Проверьте размеры постера. Максимум 24 мегапикселя.');
    if Graphic is TJPEGImage then TJPEGImage(Graphic).DIBNeeded;
    Picture.Assign(Graphic);
  finally
    Graphic.Free;
  end;
end;

class function TPosterService.Preview(const Folder, Name: string;
  Picture: TPicture): string;
var
  FileName: string;
  Buffer: TMemoryStream;
begin
  Picture.Assign(nil);
  Result := 'Нет постера';
  if Trim(Name) = '' then Exit;
  Result := 'Файл недоступен';
  if (Name <> ExtractFileName(Name)) or (Pos(':', Name) > 0) then Exit;
  FileName := IncludeTrailingPathDelimiter(Folder) + Name;
  if not FileExists(FileName) then Exit;
  Buffer := TMemoryStream.Create;
  try
    try
      ReadPicture(FileName, Buffer, Picture);
      Result := '';
    except
      on E: Exception do
      begin
        Picture.Assign(nil);
        Result := 'Ошибка чтения постера';
      end;
    end;
  finally
    Buffer.Free;
  end;
end;

// CREATE_NEW исключает перезапись существующего изображения.
class function TPosterService.Store(const Folder, Name: string;
  Bytes: TMemoryStream): string;
var
  Handle: THandle;
  Target: THandleStream;
begin
  if (Folder = '') or (Name = '') or (Name <> ExtractFileName(Name)) or
     (Pos(':', Name) > 0) or (Bytes.Size = 0) then
    raise Exception.Create('Не удалось подготовить постер к записи.');
  if not ForceDirectories(Folder) then
    raise Exception.Create('Невозможно создать папку постеров.');
  Result := IncludeTrailingPathDelimiter(Folder) + Name;
  Handle := Winapi.Windows.CreateFile(PChar(Result), GENERIC_WRITE, 0, nil,
    CREATE_NEW, FILE_ATTRIBUTE_NORMAL, 0);
  if Handle = INVALID_HANDLE_VALUE then RaiseLastOSError;
  try
    try
      Target := THandleStream.Create(Handle);
      try
        Bytes.Position := 0;
        Target.CopyFrom(Bytes, Bytes.Size);
      finally
        Target.Free;
      end;
    finally
      CloseHandle(Handle);
    end;
  except
    System.SysUtils.DeleteFile(Result);
    raise;
  end;
end;

end.
