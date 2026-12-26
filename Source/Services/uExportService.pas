unit uExportService;

interface

uses Data.DB;

type
  TExportFormat = (efExcel, efCSV, efText);

  TExportService = class
  public
    class procedure ExportCatalog(Data: TDataSet; const Folder: string;
      Kind: TExportFormat); static;
  end;

implementation

uses
  System.SysUtils, System.Classes, System.Variants, System.Win.ComObj,
  Winapi.Windows, Vcl.Dialogs, Vcl.Forms;

const
  FieldNames: array[0..8] of string = ('title', 'director', 'genre_text',
    'release_year', 'duration_min', 'rating', 'age_category', 'film_format', 'country');
  Headers: array[0..8] of string = ('Название фильма', 'Режиссёр', 'Жанр',
    'Год выпуска', 'Длительность (мин)', 'Рейтинг', 'Возраст', 'Формат', 'Страна');
  Extensions: array[TExportFormat] of string = ('xlsx', 'csv', 'txt');
  Filters: array[TExportFormat] of string = (
    'Книга Excel (*.xlsx)|*.xlsx', 'CSV UTF-8 (*.csv)|*.csv',
    'Текстовый документ (*.txt)|*.txt');

type
  TExportRow = array[0..8] of Variant;
  TExportRows = TArray<TExportRow>;

function NumericColumn(I: Integer): Boolean;
begin
  Result := I in [3, 4, 5];
end;

// Снимок текущего запроса: учитывает SQL WHERE, Filter и Sort.
function Capture(Data: TDataSet): TExportRows;
var
  Mark: TBookmark;
  N, I: Integer;
  F: TField;
begin
  Result := nil;
  if Data = nil then raise Exception.Create('Каталог недоступен.');
  if not Data.Active then raise Exception.Create('Каталог закрыт.');
  if Data.IsEmpty then Exit;

  Mark := Data.Bookmark;
  Data.DisableControls;
  try
    Data.First;
    while not Data.Eof do
    begin
      N := Length(Result);
      SetLength(Result, N + 1);
      for I := Low(FieldNames) to High(FieldNames) do
      begin
        F := Data.FieldByName(FieldNames[I]);
        if F.IsNull then Result[N][I] := Null
        else if I = 5 then Result[N][I] := F.AsFloat
        else if NumericColumn(I) then Result[N][I] := F.AsInteger
        else Result[N][I] := F.AsString;
      end;
      Data.Next;
    end;
  finally
    try
      if Data.BookmarkValid(Mark) then Data.Bookmark := Mark;
    finally
      Data.FreeBookmark(Mark);
      Data.EnableControls;
    end;
  end;
end;

function DisplayValue(const V: Variant; Column: Integer): string;
var FS: TFormatSettings;
begin
  if VarIsNull(V) or VarIsEmpty(V) then Exit('');
  if Column = 5 then
  begin
    // Экспорт для русскоязычной локали с десятичной запятой.
    FS := TFormatSettings.Create;
    FS.DecimalSeparator := ',';
    Result := FormatFloat('0.0', Double(V), FS);
  end
  else Result := VarToStr(V);
end;

// Текст, похожий на формулу, защищаем при импорте в таблицу.
// Числовые поля передаются отдельно и не изменяются.
function SafeSpreadsheetText(const S: string): string;
var T: string;
begin
  Result := S;
  if S = '' then Exit;
  T := TrimLeft(S);
  if (S[1] = #9) or (S[1] = #10) or (S[1] = #13) then
  begin
    Result := '''' + S;
    Exit;
  end;
  if T <> '' then
    if CharInSet(T[1], ['=', '+', '-', '@']) then
      Result := '''' + S;
end;

function CsvQuote(const S: string): string;
begin
  Result := '"' + StringReplace(S, '"', '""', [rfReplaceAll]) + '"';
end;

// UTF-8 с BOM; корректные кавычки и разделитель для Excel.
procedure WriteCSV(const Rows: TExportRows; const FileName: string);
var
  L: TStringList;
  Row: TExportRow;
  I: Integer;
  S, Cell: string;
begin
  L := TStringList.Create;
  try
    S := '';
    for I := Low(Headers) to High(Headers) do
    begin
      if I > 0 then S := S + ';';
      S := S + CsvQuote(Headers[I]);
    end;
    L.Add(S);
    for Row in Rows do
    begin
      S := '';
      for I := Low(Row) to High(Row) do
      begin
        if I > 0 then S := S + ';';
        Cell := DisplayValue(Row[I], I);
        if NumericColumn(I) then S := S + Cell
        else S := S + CsvQuote(SafeSpreadsheetText(Cell));
      end;
      L.Add(S);
    end;
    L.WriteBOM := True;
    L.SaveToFile(FileName, TEncoding.UTF8);
  finally
    L.Free;
  end;
end;

procedure WriteText(const Rows: TExportRows; const FileName: string);
var
  L: TStringList;
  Row: TExportRow;
  I, N: Integer;
  S: string;
begin
  L := TStringList.Create;
  try
    L.Add('Cinema 2.0 — экспорт каталога');
    L.Add('Дата: ' + FormatDateTime('dd.mm.yyyy hh:nn:ss', Now));
    L.Add('Фильмов: ' + IntToStr(Length(Rows)));
    L.Add('');
    N := 0;
    for Row in Rows do
    begin
      Inc(N);
      L.Add(Format('Фильм № %d', [N]));
      for I := Low(Row) to High(Row) do
      begin
        S := DisplayValue(Row[I], I);
        if S = '' then S := '—';
        L.Add(Headers[I] + ': ' + S);
      end;
      L.Add('');
    end;
    L.WriteBOM := True;
    L.SaveToFile(FileName, TEncoding.UTF8);
  finally
    L.Free;
  end;
end;

// OLE: создаём отдельную книгу Excel и сохраняем её в XLSX.
// Все значения передаются одним двумерным массивом, а не по одной ячейке.
procedure WriteExcel(const Rows: TExportRows; const FileName: string);
const
  xlOpenXMLWorkbook = 51;
  xlWBATWorksheet = -4167;
var
  XL, Book, Sheet, Values, HeaderRange, FullRange: OleVariant;
  I, J, LastRow: Integer;
  KeepOpen: Boolean;
  Address: string;
begin
  if Length(Rows) > 1048575 then
    raise Exception.Create('Слишком много строк для одного листа Excel.');
  XL := Unassigned;
  Book := Unassigned;
  Sheet := Unassigned;
  HeaderRange := Unassigned;
  FullRange := Unassigned;
  Values := Unassigned;
  KeepOpen := False;
  try
    try
      XL := CreateOleObject('Excel.Application');
    except
      on E: Exception do
        raise Exception.Create('Не удалось запустить Microsoft Excel. ' +
          'Если Excel недоступен, воспользуйтесь экспортом в CSV.' + sLineBreak + E.Message);
    end;

    XL.Visible := False;
    Book := XL.Workbooks.Add(xlWBATWorksheet);
    Sheet := Book.Worksheets[1];
    Sheet.Name := 'Фильмы';
    LastRow := Length(Rows) + 1;
    Address := 'A1:I' + IntToStr(LastRow);

    Values := VarArrayCreate([1, LastRow, 1, Length(Headers)], varVariant);
    for J := Low(Headers) to High(Headers) do
      Values[1, J + 1] := WideString(Headers[J]);

    for I := 0 to High(Rows) do
      for J := Low(Headers) to High(Headers) do
      begin
        if VarIsNull(Rows[I][J]) or VarIsEmpty(Rows[I][J]) then
          Values[I + 2, J + 1] := WideString('')
        else if NumericColumn(J) then
          Values[I + 2, J + 1] := Rows[I][J]
        else
          Values[I + 2, J + 1] := WideString(SafeSpreadsheetText(VarToStr(Rows[I][J])));
      end;

    // Формат задаётся до записи: текст, включая возраст 12+, остаётся текстом.
    Sheet.Range['A:C'].NumberFormat := '@';
    Sheet.Range['G:I'].NumberFormat := '@';
    Sheet.Range['D:E'].NumberFormat := '0';
    Sheet.Range['F:F'].NumberFormat := '0.0';

    FullRange := Sheet.Range[Address];
    FullRange.Value2 := Values;
    FullRange.Font.Name := 'Calibri';
    HeaderRange := Sheet.Range['A1:I1'];
    HeaderRange.Font.Bold := True;
    HeaderRange.Font.Color := RGB(255, 255, 255);
    HeaderRange.Interior.Color := RGB(33, 49, 74);
    HeaderRange.RowHeight := 28;
    Sheet.Columns.AutoFit;
    // Ограничение ширины длинных текстовых полей сохраняет читаемость.
    Sheet.Range['A:A'].ColumnWidth := 40;
    Sheet.Range['B:B'].ColumnWidth := 32;
    Sheet.Range['I:I'].ColumnWidth := 28;
    if LastRow > 1 then
    begin
      Sheet.Range['A2:B' + IntToStr(LastRow)].WrapText := True;
      Sheet.Range['I2:I' + IntToStr(LastRow)].WrapText := True;
      FullRange.Rows.AutoFit;
    end;
    FullRange.AutoFilter;
    XL.ActiveWindow.SplitRow := 1;
    XL.ActiveWindow.FreezePanes := True;

    // Диалог сохранения уже подтвердил замену выбранного пользователем файла.
    XL.DisplayAlerts := False;
    try
      Book.SaveAs(FileName, xlOpenXMLWorkbook);
    finally
      XL.DisplayAlerts := True;
    end;
    XL.Visible := True;
    KeepOpen := True; // пользователь получает открытую сохранённую книгу
  finally
    if not KeepOpen then
    begin
      if not VarIsEmpty(Book) then
        try Book.Close(False); except end;
      if not VarIsEmpty(XL) then
        try XL.Quit; except end;
    end;
    HeaderRange := Unassigned;
    FullRange := Unassigned;
    Sheet := Unassigned;
    Book := Unassigned;
    XL := Unassigned;
    Values := Unassigned;
  end;
end;

class procedure TExportService.ExportCatalog(Data: TDataSet; const Folder: string;
  Kind: TExportFormat);
var
  D: TSaveDialog;
  FileName: string;
  Rows: TExportRows;
begin
  // Снимок до модального диалога: последующее сохранение не обращается к базе.
  Rows := Capture(Data);
  if not ForceDirectories(Folder) then
    raise Exception.Create('Не удалось создать папку Report.');
  D := TSaveDialog.Create(Application.MainForm);
  try
    D.Title := 'Экспорт каталога фильмов';
    D.InitialDir := Folder;
    D.Filter := Filters[Kind];
    D.DefaultExt := Extensions[Kind];
    D.Options := [ofOverwritePrompt, ofPathMustExist, ofNoChangeDir, ofEnableSizing];
    D.FileName := 'Cinema-' + FormatDateTime('yyyymmdd-hhnnss', Now) + '.' + Extensions[Kind];
    if not D.Execute then Exit;
    FileName := ExpandFileName(D.FileName);
    // Не меняем подтверждённое имя молча, чтобы не затереть другой файл.
    if not SameText(ExtractFileExt(FileName), '.' + Extensions[Kind]) then
      raise Exception.Create('Для выбранного формата укажите расширение .' + Extensions[Kind]);
  finally
    D.Free;
  end;
  case Kind of
    efExcel: WriteExcel(Rows, FileName);
    efCSV: WriteCSV(Rows, FileName);
    efText: WriteText(Rows, FileName);
  end;
  MessageDlg(Format('Экспорт завершён. Фильмов: %d%s%s',
    [Length(Rows), sLineBreak, FileName]), mtInformation, [mbOK], 0);
end;

end.
