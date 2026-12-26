unit uReportService;

interface

uses Data.DB;

type
  TReportService = class
  public
    class procedure ShowCatalog(Data: TDataSet; const Folder: string); static;
  end;

implementation

uses
  System.SysUtils, System.Classes, Winapi.Windows, Winapi.ShellAPI,
  Vcl.Dialogs, Vcl.Forms, Vcl.Graphics, Vcl.Controls, Vcl.StdCtrls,
  Vcl.ExtCtrls
{$IFDEF CINEMA_FASTREPORT}
  , Vcl.Printers, Datasnap.DBClient, MidasLib, frxClass, frxDBSet, frxExportPDF
{$ENDIF}
  ;

type
  TReportKind = (rkCatalog, rkGenres, rkTop, rkYears, rkDirectors,
    rkFavorites, rkDuration, rkSummary);

const
  ReportNames: array[TReportKind] of string = (
    'Каталог фильмов', 'Фильмы по жанрам', 'Топ-10 по рейтингу',
    'Фильмы по годам выпуска', 'Фильмы по режиссёрам',
    'Избранные фильмы', 'Статистика длительности', 'Сводный аналитический отчёт');
  ReportSlugs: array[TReportKind] of string = (
    'catalog', 'genres', 'top10', 'years', 'directors',
    'favorites', 'duration', 'summary');

type
  TFilmReportItem = record
    Title, Director, Genre: string;
    Year, Minutes: Integer;
    HasYear, HasMinutes, Rated, Favorite: Boolean;
    Rating: Double;
  end;

  TFilmReportItems = TArray<TFilmReportItem>;

  TReportRow = record
    Cells: TArray<string>;
  end;

  TReportStats = record
    Count, RatedCount, DurationCount, FavoriteCount: Integer;
    TotalMinutes: Int64;
    TotalRating: Double;
    MinMinutes, MaxMinutes: Integer;
    MinRating, MaxRating: Double;
    procedure Add(const F: TFilmReportItem);
    function AverageRating: string;
    function AverageDuration: string;
  end;

  TCatalogReport = record
    Kind: TReportKind;
    Headers: TArray<string>;
    Widths: TArray<Integer>; // ширина столбцов в единицах FastReport, сумма 990
    Rows: TArray<TReportRow>;
    Created: TDateTime;
    Note, Summary: string;
    procedure SetColumns(const Names: array of string; const Sizes: array of Integer);
    procedure AddRow(const Values: array of string);
  end;

  TReportGroup = record
    Key: string;
    Stats: TReportStats;
  end;

  TReportGroups = TArray<TReportGroup>;

procedure TReportStats.Add(const F: TFilmReportItem);
begin
  Inc(Count);
  if F.Favorite then Inc(FavoriteCount);
  if F.HasMinutes then
  begin
    if (DurationCount = 0) or (F.Minutes < MinMinutes) then MinMinutes := F.Minutes;
    if (DurationCount = 0) or (F.Minutes > MaxMinutes) then MaxMinutes := F.Minutes;
    Inc(DurationCount);
    Inc(TotalMinutes, F.Minutes);
  end;
  if F.Rated then
  begin
    if (RatedCount = 0) or (F.Rating < MinRating) then MinRating := F.Rating;
    if (RatedCount = 0) or (F.Rating > MaxRating) then MaxRating := F.Rating;
    Inc(RatedCount);
    TotalRating := TotalRating + F.Rating;
  end;
end;

function TReportStats.AverageRating: string;
begin
  Result := '—';
  if RatedCount > 0 then Result := FormatFloat('0.0', TotalRating / RatedCount);
end;

function TReportStats.AverageDuration: string;
begin
  Result := '—';
  if DurationCount > 0 then Result := FormatFloat('0.0', TotalMinutes / DurationCount);
end;

procedure TCatalogReport.SetColumns(const Names: array of string; const Sizes: array of Integer);
var I: Integer;
begin
  if Length(Names) <> Length(Sizes) then
    raise Exception.Create('Ошибка конфигурации столбцов отчёта.');
  SetLength(Headers, Length(Names));
  SetLength(Widths, Length(Names));
  for I := 0 to High(Names) do
  begin
    Headers[I] := Names[I];
    Widths[I] := Sizes[I];
  end;
end;

procedure TCatalogReport.AddRow(const Values: array of string);
var I, N: Integer;
begin
  if Length(Values) <> Length(Headers) then
    raise Exception.Create('Количество ячеек не соответствует столбцам отчёта.');
  N := Length(Rows);
  SetLength(Rows, N + 1);
  SetLength(Rows[N].Cells, Length(Values));
  for I := 0 to High(Values) do Rows[N].Cells[I] := Values[I];
end;

function ValueOrDash(const S: string): string;
begin
  Result := Trim(S);
  if Result = '' then Result := '—';
end;

function IntOrDash(Value: Integer; HasValue: Boolean): string;
begin
  if HasValue then Result := IntToStr(Value) else Result := '—';
end;

function RatingText(Value: Double; HasValue: Boolean): string;
begin
  if HasValue then Result := FormatFloat('0.0', Value) else Result := '—';
end;

// Снимок сохраняет реальную выборку, текущий порядок и выбранную запись.
function Capture(Data: TDataSet): TFilmReportItems;
var
  Mark: TBookmark;
  I: Integer;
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
      I := Length(Result);
      SetLength(Result, I + 1);
      with Result[I] do
      begin
        Title := Data.FieldByName('title').AsString;
        Director := Data.FieldByName('director').AsString;
        Genre := Data.FieldByName('genre_text').AsString;
        F := Data.FieldByName('release_year');
        HasYear := not F.IsNull;
        if HasYear then Year := F.AsInteger;
        F := Data.FieldByName('duration_min');
        HasMinutes := not F.IsNull;
        if HasMinutes then Minutes := F.AsInteger;
        F := Data.FieldByName('rating');
        Rated := not F.IsNull;
        if Rated then Rating := F.AsFloat;
        F := Data.FieldByName('is_favorite');
        Favorite := False;
        if not F.IsNull then Favorite := F.AsBoolean;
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

function ComputeStats(const Films: TFilmReportItems): TReportStats;
var F: TFilmReportItem;
begin
  Result := Default(TReportStats);
  for F in Films do Result.Add(F);
end;

function StatsText(const S: TReportStats): string;
begin
  Result := Format('Фильмов: %d  |  Всего минут: %d  |  Средний рейтинг: %s  |  Оценок: %d',
    [S.Count, S.TotalMinutes, S.AverageRating, S.RatedCount]);
end;

procedure AddFilmColumns(var R: TCatalogReport);
begin
  R.SetColumns(['№', 'Название фильма', 'Режиссёр', 'Жанр', 'Год', 'Минуты', 'Рейтинг'],
    [40, 285, 235, 165, 65, 95, 105]);
end;

procedure AddFilmRow(var R: TCatalogReport; const F: TFilmReportItem);
begin
  R.AddRow([IntToStr(Length(R.Rows) + 1), ValueOrDash(F.Title),
    ValueOrDash(F.Director), ValueOrDash(F.Genre), IntOrDash(F.Year, F.HasYear),
    IntOrDash(F.Minutes, F.HasMinutes), RatingText(F.Rating, F.Rated)]);
end;

procedure BuildFilmReport(var R: TCatalogReport; const Films: TFilmReportItems);
var
  Selected: TFilmReportItems;
  F, Temp: TFilmReportItem;
  I, J, N: Integer;
begin
  AddFilmColumns(R);
  SetLength(Selected, 0);
  for F in Films do
  begin
    if (R.Kind = rkTop) and not F.Rated then Continue;
    if (R.Kind = rkFavorites) and not F.Favorite then Continue;
    N := Length(Selected);
    SetLength(Selected, N + 1);
    Selected[N] := F;
  end;
  if R.Kind = rkTop then
  begin
    // Стабильная сортировка по убыванию исходного числового рейтинга.
    for I := 1 to High(Selected) do
    begin
      Temp := Selected[I];
      J := I - 1;
      while J >= 0 do
      begin
        if Selected[J].Rating >= Temp.Rating then Break;
        Selected[J + 1] := Selected[J];
        Dec(J);
      end;
      Selected[J + 1] := Temp;
    end;
    if Length(Selected) > 10 then SetLength(Selected, 10);
    R.Note := 'До 10 фильмов с оценкой из текущей выборки. NULL исключается, 0 учитывается.';
  end;
  if R.Kind = rkFavorites then
    R.Note := 'Избранные фильмы из текущей выборки.';
  for F in Selected do AddFilmRow(R, F);
  R.Summary := StatsText(ComputeStats(Selected));
end;

procedure GroupAdd(var Groups: TReportGroups; const Key: string; const F: TFilmReportItem);
var I: Integer;
begin
  for I := 0 to High(Groups) do
    if SameText(Groups[I].Key, Key) then
    begin
      Groups[I].Stats.Add(F);
      Exit;
    end;
  I := Length(Groups);
  SetLength(Groups, I + 1);
  Groups[I].Key := Key;
  Groups[I].Stats.Add(F);
end;

procedure SortGroups(var Groups: TReportGroups; Kind: TReportKind);
var I, J, A, B: Integer; Temp: TReportGroup; MoveItem: Boolean;
begin
  for I := 1 to High(Groups) do
  begin
    Temp := Groups[I];
    J := I - 1;
    while J >= 0 do
    begin
      if Kind = rkGenres then
      begin
        if Groups[J].Stats.Count = Temp.Stats.Count then
          MoveItem := CompareText(Groups[J].Key, Temp.Key) > 0
        else MoveItem := Groups[J].Stats.Count < Temp.Stats.Count;
      end
      else if Kind = rkYears then
      begin
        A := StrToIntDef(Groups[J].Key, MaxInt);
        B := StrToIntDef(Temp.Key, MaxInt);
        MoveItem := A > B;
      end
      else MoveItem := CompareText(Groups[J].Key, Temp.Key) > 0;
      if not MoveItem then Break;
      Groups[J + 1] := Groups[J];
      Dec(J);
    end;
    Groups[J + 1] := Temp;
  end;
end;

procedure BuildGroupedReport(var R: TCatalogReport; const Films: TFilmReportItems);
var Groups: TReportGroups; F: TFilmReportItem; G: TReportGroup; Key, CaptionText: string;
begin
  Groups := nil;
  case R.Kind of
    rkGenres: CaptionText := 'Жанр';
    rkYears: CaptionText := 'Год выпуска';
  else
    CaptionText := 'Режиссёр';
  end;
  R.SetColumns(['№', CaptionText, 'Фильмов', 'Оценок', 'Ср. рейтинг',
    'Всего минут', 'Ср. минут'], [40, 310, 100, 100, 140, 150, 150]);
  for F in Films do
  begin
    case R.Kind of
      rkGenres: Key := ValueOrDash(F.Genre);
      rkYears: Key := IntOrDash(F.Year, F.HasYear);
    else
      Key := ValueOrDash(F.Director);
    end;
    GroupAdd(Groups, Key, F);
  end;
  SortGroups(Groups, R.Kind);
  for G in Groups do
    R.AddRow([IntToStr(Length(R.Rows) + 1), G.Key, IntToStr(G.Stats.Count),
      IntToStr(G.Stats.RatedCount), G.Stats.AverageRating,
      IntToStr(G.Stats.TotalMinutes), G.Stats.AverageDuration]);
  R.Summary := Format('Групп: %d  |  %s', [Length(Groups), StatsText(ComputeStats(Films))]);
end;

procedure BuildDurationReport(var R: TCatalogReport; const Films: TFilmReportItems);
const Labels: array[0..4] of string =
  ('До 90 мин включительно', '91–120 мин', '121–150 мин', '151 мин и больше', 'Не указано');
var
  Buckets: array[0..4] of TReportStats;
  S: TReportStats;
  F: TFilmReportItem;
  I: Integer;
begin
  R.SetColumns(['Диапазон', 'Фильмов', 'Всего минут', 'Среднее, мин', 'Средний рейтинг'],
    [360, 140, 160, 165, 165]);
  for I := Low(Buckets) to High(Buckets) do Buckets[I] := Default(TReportStats);
  for F in Films do
  begin
    if not F.HasMinutes then I := 4
    else if F.Minutes <= 90 then I := 0
    else if F.Minutes <= 120 then I := 1
    else if F.Minutes <= 150 then I := 2
    else I := 3;
    Buckets[I].Add(F);
  end;
  for I := Low(Buckets) to High(Buckets) do
    R.AddRow([Labels[I], IntToStr(Buckets[I].Count),
      IntToStr(Buckets[I].TotalMinutes), Buckets[I].AverageDuration, Buckets[I].AverageRating]);
  S := ComputeStats(Films);
  R.Summary := Format('Фильмов: %d | Всего минут: %d | Среднее: %s | Минимум: %s | Максимум: %s',
    [S.Count, S.TotalMinutes, S.AverageDuration,
     IntOrDash(S.MinMinutes, S.DurationCount > 0), IntOrDash(S.MaxMinutes, S.DurationCount > 0)]);
end;

procedure BuildSummaryReport(var R: TCatalogReport; const Films: TFilmReportItems);
var S: TReportStats; F: TFilmReportItem; Genres, Directors, Years: TReportGroups;
begin
  R.SetColumns(['Показатель', 'Значение'], [650, 340]);
  S := ComputeStats(Films);
  Genres := nil;
  Directors := nil;
  Years := nil;
  for F in Films do
  begin
    if Trim(F.Genre) <> '' then GroupAdd(Genres, Trim(F.Genre), F);
    if Trim(F.Director) <> '' then GroupAdd(Directors, Trim(F.Director), F);
    if F.HasYear then GroupAdd(Years, IntToStr(F.Year), F);
  end;
  R.AddRow(['Количество фильмов', IntToStr(S.Count)]);
  R.AddRow(['Жанров в выборке', IntToStr(Length(Genres))]);
  R.AddRow(['Режиссёров в выборке', IntToStr(Length(Directors))]);
  R.AddRow(['Различных годов выпуска', IntToStr(Length(Years))]);
  R.AddRow(['Избранных фильмов', IntToStr(S.FavoriteCount)]);
  R.AddRow(['Фильмов с оценкой', IntToStr(S.RatedCount)]);
  R.AddRow(['Фильмов без оценки', IntToStr(S.Count - S.RatedCount)]);
  R.AddRow(['Средний рейтинг', S.AverageRating]);
  R.AddRow(['Минимальный рейтинг', RatingText(S.MinRating, S.RatedCount > 0)]);
  R.AddRow(['Максимальный рейтинг', RatingText(S.MaxRating, S.RatedCount > 0)]);
  R.AddRow(['Общая длительность, мин', IntToStr(S.TotalMinutes)]);
  R.AddRow(['Средняя длительность, мин', S.AverageDuration]);
  R.AddRow(['Минимальная длительность, мин', IntOrDash(S.MinMinutes, S.DurationCount > 0)]);
  R.AddRow(['Максимальная длительность, мин', IntOrDash(S.MaxMinutes, S.DurationCount > 0)]);
  R.Summary := StatsText(S);
end;

function BuildReport(Kind: TReportKind; const Films: TFilmReportItems): TCatalogReport;
begin
  Result := Default(TCatalogReport);
  Result.Kind := Kind;
  Result.Created := Now;
  Result.Note := 'Данные из текущей выборки каталога.';
  case Kind of
    rkCatalog, rkTop, rkFavorites: BuildFilmReport(Result, Films);
    rkGenres, rkYears, rkDirectors: BuildGroupedReport(Result, Films);
    rkDuration: BuildDurationReport(Result, Films);
    rkSummary: BuildSummaryReport(Result, Films);
  end;
end;

function ChooseReport(out Kind: TReportKind): Boolean;
var
  D: TForm;
  L: TListBox;
  Header: TLabel;
  Panel: TPanel;
  B: TButton;
  K: TReportKind;

  function Px(N: Integer): Integer;
  begin
    Result := MulDiv(N, D.CurrentPPI, 96);
  end;

begin
  D := TForm.CreateNew(Application.MainForm);
  try
    D.Caption := 'Cinema 2.0 — отчёты';
    D.BorderStyle := bsDialog;
    D.Position := poScreenCenter;
    D.ClientWidth := Px(480);
    D.ClientHeight := Px(335);
    D.Font.Name := 'Segoe UI';
    D.Font.Size := 10;
    Header := TLabel.Create(D);
    Header.Parent := D;
    Header.Align := alTop;
    Header.AlignWithMargins := True;
    Header.Margins.Left := Px(12);
    Header.Margins.Top := Px(12);
    Header.Margins.Right := Px(12);
    Header.Margins.Bottom := Px(8);
    Header.Caption := 'Выберите отчёт по текущей выборке каталога';
    Panel := TPanel.Create(D);
    Panel.Parent := D;
    Panel.Align := alBottom;
    Panel.Height := Px(56);
    Panel.BevelOuter := bvNone;
    B := TButton.Create(D);
    B.Parent := Panel;
    B.SetBounds(Px(226), Px(10), Px(120), Px(34));
    B.Caption := 'Сформировать';
    B.ModalResult := mrOk;
    B.Default := True;
    B := TButton.Create(D);
    B.Parent := Panel;
    B.SetBounds(Px(354), Px(10), Px(114), Px(34));
    B.Caption := 'Отмена';
    B.ModalResult := mrCancel;
    B.Cancel := True;
    L := TListBox.Create(D);
    L.Parent := D;
    L.Align := alClient;
    L.AlignWithMargins := True;
    L.Margins.Left := Px(12);
    L.Margins.Top := 0;
    L.Margins.Right := Px(12);
    L.Margins.Bottom := 0;
    for K := Low(TReportKind) to High(TReportKind) do
      L.Items.Add(ReportNames[K]);
    L.ItemIndex := 0;
    D.ActiveControl := L;
    Result := (D.ShowModal = mrOk) and (L.ItemIndex >= 0);
    if Result then Kind := TReportKind(L.ItemIndex);
  finally
    D.Free;
  end;
end;

function Html(const S: string): string;
begin
  Result := StringReplace(S, '&', '&amp;', [rfReplaceAll]);
  Result := StringReplace(Result, '<', '&lt;', [rfReplaceAll]);
  Result := StringReplace(Result, '>', '&gt;', [rfReplaceAll]);
  Result := StringReplace(Result, '"', '&quot;', [rfReplaceAll]);
end;

// Запасной вариант: документ для браузера с повторяемой шапкой таблицы.
procedure ShowHtml(const R: TCatalogReport; const Folder: string);
var
  L: TStringList;
  Row: TReportRow;
  I: Integer;
  FileName: string;
begin
  FileName := IncludeTrailingPathDelimiter(Folder) +
    'Cinema-' + ReportSlugs[R.Kind] + '-' + FormatDateTime('yyyymmdd-hhnnss-zzz', R.Created) + '.html';
  L := TStringList.Create;
  try
    L.Add('<!doctype html><html lang="ru"><head><meta charset="utf-8">');
    L.Add('<title>Cinema 2.0 — ' + Html(ReportNames[R.Kind]) + '</title>');
    L.Add('<style>@page{size:A4 landscape;margin:14mm}');
    L.Add('body{font:14px Segoe UI,Arial,sans-serif;color:#18243a;margin:32px}');
    L.Add('h1{font-size:24px;margin:0 0 8px} p{margin:8px 0 20px}');
    L.Add('table{border-collapse:collapse;width:100%;table-layout:fixed}');
    L.Add('th,td{border:1px solid #b9c2d0;text-align:left;padding:8px;overflow-wrap:anywhere}');
    L.Add('th{background:#e8edf4}');
    L.Add('tr{break-inside:avoid;page-break-inside:avoid} thead{display:table-header-group}');
    L.Add('.summary{margin-top:18px;padding:12px;background:#e8edf4;break-inside:avoid}');
    L.Add('button{padding:10px 18px;margin-bottom:20px;cursor:pointer}');
    L.Add('@media print{body{margin:0}button{display:none}th,.summary{print-color-adjust:exact}}');
    L.Add('</style></head><body>');
    L.Add('<button onclick="window.print()">Печать / PDF</button>');
    L.Add('<h1>Cinema 2.0 — ' + Html(ReportNames[R.Kind]) + '</h1>');
    L.Add('<p>Дата формирования: ' + Html(FormatDateTime('dd.mm.yyyy hh:nn:ss', R.Created)) +
      ' · ' + Html(R.Note) + '</p>');
    L.Add('<table><colgroup>');
    for I := 0 to High(R.Widths) do
      L.Add('<col style="width:' + FormatFloat('0.00', R.Widths[I] * 100 / 990, TFormatSettings.Invariant) + '%">');
    L.Add('</colgroup><thead><tr>');
    for I := 0 to High(R.Headers) do
      L.Add('<th>' + Html(R.Headers[I]) + '</th>');
    L.Add('</tr></thead><tbody>');
    for Row in R.Rows do
    begin
      L.Add('<tr>');
      for I := Low(Row.Cells) to High(Row.Cells) do
        L.Add('<td>' + Html(Row.Cells[I]) + '</td>');
      L.Add('</tr>');
    end;
    if Length(R.Rows) = 0 then
      L.Add('<tr><td colspan="' + IntToStr(Length(R.Headers)) + '">Нет данных для этого отчёта.</td></tr>');
    L.Add('</tbody></table><div class="summary"><strong>Итоги</strong><p>' +
      Html(R.Summary) + '</p></div></body></html>');
    L.SaveToFile(FileName, TEncoding.UTF8);
  finally
    L.Free;
  end;
  if NativeInt(ShellExecute(0, 'open', PChar(FileName), nil, nil, SW_SHOWNORMAL)) <= 32 then
    raise Exception.Create('Документ сохранён, но браузер не открылся: ' + FileName);
end;

{$IFDEF CINEMA_FASTREPORT}
// FastReport получает автономный набор данных: чтение отчёта не сдвинет каталог.
procedure ShowFastReport(const R: TCatalogReport; const Folder: string);
var
  Snapshot: TClientDataSet;
  Source: TfrxDBDataset;
  Report: TfrxReport;
  PDF: TfrxPDFExport;
  Page: TfrxReportPage;
  DataPage: TfrxDataPage;
  Band: TfrxBand;
  Master: TfrxMasterData;
  Memo: TfrxMemoView;
  Row: TReportRow;
  I, X: Integer;

  function AddMemo(AParent: TfrxBand; const S: string;
    ALeft, ATop, AWidth, AHeight: Integer; BoldText, Grid: Boolean): TfrxMemoView;
  begin
    Result := TfrxMemoView.Create(AParent);
    Result.CreateUniqueName;
    Result.SetBounds(ALeft, ATop, AWidth, AHeight);
    Result.Text := S;
    Result.Font.Name := 'Segoe UI';
    Result.Font.Size := 10;
    if BoldText then Result.Font.Style := [fsBold];
    if Grid then Result.Frame.Typ := [ftLeft, ftTop, ftRight, ftBottom];
  end;

begin
  Snapshot := TClientDataSet.Create(nil);
  try
    for I := 0 to High(R.Headers) do
      Snapshot.FieldDefs.Add('col_' + IntToStr(I), ftWideString, 255);
    Snapshot.CreateDataSet;
    for Row in R.Rows do
    begin
      Snapshot.Append;
      for I := 0 to High(R.Headers) do
        Snapshot.FieldByName('col_' + IntToStr(I)).AsString := Row.Cells[I];
      Snapshot.Post;
    end;
    Snapshot.First;
    Source := TfrxDBDataset.Create(nil);
    try
      Source.UserName := 'CinemaFilms';
      Source.DataSet := Snapshot;
      Report := TfrxReport.Create(nil);
      try
        // Экспортный фильтр регистрируется в окне предпросмотра FastReport.
        PDF := TfrxPDFExport.Create(nil);
        try
          Report.DataSets.Add(Source);
          Report.EngineOptions.DoublePass := True;
          DataPage := TfrxDataPage.Create(Report);
          DataPage.CreateUniqueName;
          Page := TfrxReportPage.Create(Report);
          Page.CreateUniqueName;
          Page.SetDefaults;
          Page.Orientation := poLandscape;
          Page.PaperWidth := 297;
          Page.PaperHeight := 210;
          Page.LeftMargin := 10;
          Page.RightMargin := 10;
          Page.TopMargin := 10;
          Page.BottomMargin := 10;

          Band := TfrxReportTitle.Create(Page);
          Band.CreateUniqueName;
          Band.Top := 0;
          Band.Height := 58;
          Memo := AddMemo(Band, 'Cinema 2.0 — ' + ReportNames[R.Kind], 0, 0, 990, 30, True, False);
          Memo.Font.Size := 17;
          AddMemo(Band, 'Дата: ' + FormatDateTime('dd.mm.yyyy hh:nn:ss', R.Created) +
            '  |  ' + R.Note, 0, 32, 990, 22, False, False);

          Band := TfrxPageHeader.Create(Page);
          Band.CreateUniqueName;
          Band.Top := 60;
          Band.Height := 28;
          X := 0;
          for I := 0 to High(R.Headers) do
          begin
            AddMemo(Band, R.Headers[I], X, 0, R.Widths[I], 28, True, True);
            Inc(X, R.Widths[I]);
          end;

          Master := TfrxMasterData.Create(Page);
          Master.CreateUniqueName;
          Master.Top := 90;
          Master.Height := 34;
          Master.DataSet := Source;
          Master.Stretched := True;
          X := 0;
          for I := 0 to High(R.Headers) do
          begin
            Memo := AddMemo(Master, '', X, 0, R.Widths[I], 34, False, True);
            Memo.DataSet := Source;
            Memo.DataField := 'col_' + IntToStr(I);
            Memo.StretchMode := smActualHeight;
            Inc(X, R.Widths[I]);
          end;

          Band := TfrxReportSummary.Create(Page);
          Band.CreateUniqueName;
          Band.Top := 130;
          Band.Height := 50;
          AddMemo(Band, R.Summary, 0, 5, 990, 40, True, False);
          Band := TfrxPageFooter.Create(Page);
          Band.CreateUniqueName;
          Band.Top := 185;
          Band.Height := 24;
          AddMemo(Band, 'Страница [Page#] из [TotalPages#]', 0, 0, 990, 24, False, False);

          Report.SaveToFile(IncludeTrailingPathDelimiter(Folder) + ReportSlugs[R.Kind] + '.fr3');
          Report.ShowReport(True);
        finally
          PDF.Free;
        end;
      finally
        Report.Free;
      end;
    finally
      Source.Free;
    end;
  finally
    Snapshot.Free;
  end;
end;
{$ENDIF}

class procedure TReportService.ShowCatalog(Data: TDataSet; const Folder: string);
var
  R: TCatalogReport;
  Kind: TReportKind;
begin
  if not ChooseReport(Kind) then Exit;
  if not ForceDirectories(Folder) then
    raise Exception.Create('Не удалось создать папку Report.');
  R := BuildReport(Kind, Capture(Data));
{$IFDEF CINEMA_FASTREPORT}
  if Length(R.Rows) = 0 then
  begin
    ShowMessage('По текущим условиям фильмы не найдены.');
    Exit;
  end;
  ShowFastReport(R, Folder);
{$ELSE}
  ShowHtml(R, Folder);
{$ENDIF}
end;

end.
