unit uAnalyticsService;

interface

uses
  System.Classes, System.SysUtils, Data.DB, Data.Win.ADODB;

type
  TMetric = record
    Caption: string;
    Value: Integer;
  end;
  TMetrics = array of TMetric;

  TGenreStat = record
    ID, Total, Scored: Integer;
    Caption: string;
    Sum: Double;
  end;
  TGenreStats = array of TGenreStat;

  TAnalyticsService = class
  private
    FConnection: TADOConnection;
    FGroups: TADOQuery;
    FCount, FScored: Integer;
    FMinutes: Int64;
    FSum: Double;
    procedure Reset;
    procedure Finish;
    procedure CountCountry(const S: string);
    procedure ReadFilm(Q: TDataSet);
  public
    Years, Countries, Ages, Directors: TMetrics;
    SelectionGroups: TGenreStats;
    Histogram: array[0..9] of Integer;
    constructor Create(Connection: TADOConnection);
    destructor Destroy; override;
    procedure Load(GenreID: Integer);
    procedure LoadSelection(Rows: TDataSet; GenreID: Integer; Genres: TStrings);
    function AverageText: string;
    function DurationText: string;
    property FilmCount: Integer read FCount;
    property ScoreCount: Integer read FScored;
    property Groups: TADOQuery read FGroups;
  end;

implementation

uses uQueries;

procedure AddValue(var Values: TMetrics; const S: string);
var
  I: Integer;
  Key: string;
begin
  Key := Trim(S);
  if Key = '' then Key := 'Не указано';
  for I := 0 to High(Values) do
    if SameText(Values[I].Caption, Key) then
    begin
      Inc(Values[I].Value);
      Exit;
    end;
  I := Length(Values);
  SetLength(Values, I + 1);
  Values[I].Caption := Key;
  Values[I].Value := 1;
end;

// Для годов нужен хронологический порядок. При равенстве счётчиков — алфавит.
procedure OrderValues(var Values: TMetrics; ByYear: Boolean);
var
  I, J: Integer;
  Item: TMetric;
  MoveLeft: Boolean;
begin
  for I := 1 to High(Values) do
  begin
    Item := Values[I];
    J := I;
    while J > 0 do
    begin
      if ByYear or (Item.Value = Values[J - 1].Value) then
        MoveLeft := CompareText(Item.Caption, Values[J - 1].Caption) < 0
      else
        MoveLeft := Item.Value > Values[J - 1].Value;
      if not MoveLeft then Break;
      Values[J] := Values[J - 1];
      Dec(J);
    end;
    Values[J] := Item;
  end;
end;

constructor TAnalyticsService.Create(Connection: TADOConnection);
begin
  inherited Create;
  FConnection := Connection;
  FGroups := TADOQuery.Create(nil);
  FGroups.Connection := FConnection;
  FGroups.LockType := ltReadOnly;
  FGroups.CursorLocation := clUseClient;
  FGroups.CursorType := ctStatic;
end;

destructor TAnalyticsService.Destroy;
begin
  FGroups.Free;
  inherited;
end;

procedure TAnalyticsService.CountCountry(const S: string);
var
  Item: string;
  Seen: TStringList;
begin
  Seen := TStringList.Create;
  try
    for Item in S.Split([',', ';']) do
      if (Trim(Item) <> '') and (Seen.IndexOf(Trim(Item)) < 0) then
      begin
        Seen.Add(Trim(Item));
        AddValue(Countries, Item);
      end;
    if Seen.Count = 0 then AddValue(Countries, '');
  finally
    Seen.Free;
  end;
end;

procedure TAnalyticsService.ReadFilm(Q: TDataSet);
var
  R: Double;
  Bin: Integer;
begin
  Inc(FCount);
  FMinutes := FMinutes + Q.FieldByName('duration_min').AsInteger;
  AddValue(Years, Q.FieldByName('release_year').AsString);
  AddValue(Ages, Q.FieldByName('age_category').AsString);
  AddValue(Directors, Q.FieldByName('director').AsString);
  CountCountry(Q.FieldByName('country').AsString);
  if Q.FieldByName('rating').IsNull then Exit;
  R := Q.FieldByName('rating').AsFloat;
  if (R < 0) or (R > 10) then raise Exception.Create('Рейтинг вне диапазона 0–10.');
  Inc(FScored);
  FSum := FSum + R;
  Bin := Trunc(R);
  if Bin = 10 then Bin := 9;
  Inc(Histogram[Bin]);
end;

procedure TAnalyticsService.Reset;
var
  I: Integer;
begin
  FGroups.Close;
  SelectionGroups := nil;
  Years := nil;
  Countries := nil;
  Ages := nil;
  Directors := nil;
  for I := 0 to 9 do Histogram[I] := 0;
  FCount := 0;
  FScored := 0;
  FMinutes := 0;
  FSum := 0;
end;

procedure TAnalyticsService.Finish;
begin
  OrderValues(Years, True);
  OrderValues(Ages, False);
  OrderValues(Countries, False);
  OrderValues(Directors, False);
end;

// Для всего каталога сохраняем исходные агрегатные запросы Access.
procedure TAnalyticsService.Load(GenreID: Integer);
var
  Q: TADOQuery;
  Detail, Summary: string;
  Total: Integer;
begin
  Reset;
  Detail := AnalyticsFilms;
  Summary := AnalyticsGenres;
  if GenreID <> 0 then
  begin
    Detail := Detail + ' WHERE F.[genre_id] = :pGenre';
    Summary := Summary + ' WHERE G.[id] = :pGenre';
  end;
  Q := TADOQuery.Create(nil);
  try
    Q.Connection := FConnection;
    Q.LockType := ltReadOnly;
    Q.SQL.Text := Detail;
    FGroups.SQL.Text := Summary + AnalyticsGroupBy;
    if GenreID <> 0 then
    begin
      Q.Parameters.ParamByName('pGenre').Value := GenreID;
      FGroups.Parameters.ParamByName('pGenre').Value := GenreID;
    end;
    FGroups.Open;
    Q.Open;
    while not Q.Eof do
    begin
      ReadFilm(Q);
      Q.Next;
    end;
    Total := 0;
    FGroups.First;
    while not FGroups.Eof do
    begin
      Inc(Total, FGroups.FieldByName('film_total').AsInteger);
      FGroups.Next;
    end;
    FGroups.First;
    if Total <> FCount then
      raise Exception.Create('Число фильмов и сумма по жанрам различаются. Проверьте связи и обновите выборку.');
  finally
    Q.Free;
  end;
  Finish;
end;

// В выбранных строках уже учтены и SQL, и локальный ADO Filter.
// Жанры с нулём фильмов также должны быть видны на диаграмме.
procedure TAnalyticsService.LoadSelection(Rows: TDataSet; GenreID: Integer;
  Genres: TStrings);
var
  Mark: TBookmark;
  I, J, ID, Total: Integer;
  Item: TGenreStat;
  Rating: TField;
begin
  Reset;
  if not Assigned(Rows) or not Rows.Active then
    raise Exception.Create('Откройте каталог фильмов.');
  // Первая строка списка — «Все жанры».
  for I := 1 to Genres.Count - 1 do
  begin
    ID := Integer(NativeInt(Genres.Objects[I]));
    if (GenreID <> 0) and (GenreID <> ID) then Continue;
    J := Length(SelectionGroups);
    SetLength(SelectionGroups, J + 1);
    SelectionGroups[J].ID := ID;
    SelectionGroups[J].Caption := Genres[I];
  end;
  if Rows.IsEmpty then Exit;
  Rating := Rows.FieldByName('rating');
  Mark := Rows.Bookmark;
  Rows.DisableControls;
  try
    Rows.First;
    while not Rows.Eof do
    begin
      ID := Rows.FieldByName('genre_id').AsInteger;
      if (GenreID = 0) or (GenreID = ID) then
      begin
        ReadFilm(Rows);
        for I := 0 to High(SelectionGroups) do
          if SelectionGroups[I].ID = ID then
          begin
            Inc(SelectionGroups[I].Total);
            if not Rating.IsNull then
            begin
              Inc(SelectionGroups[I].Scored);
              SelectionGroups[I].Sum := SelectionGroups[I].Sum + Rating.AsFloat;
            end;
            Break;
          end;
      end;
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

  // При равенстве сохраняем алфавитный порядок справочника.
  Total := 0;
  for I := 0 to High(SelectionGroups) do
  begin
    Item := SelectionGroups[I];
    Inc(Total, Item.Total);
    J := I;
    while J > 0 do
    begin
      if SelectionGroups[J - 1].Total >= Item.Total then Break;
      SelectionGroups[J] := SelectionGroups[J - 1];
      Dec(J);
    end;
    SelectionGroups[J] := Item;
  end;
  if Total <> FCount then
    raise Exception.Create('У фильма отсутствует жанр в справочнике.');
  Finish;
end;

function TAnalyticsService.AverageText: string;
begin
  if FScored = 0 then Exit('—');
  Result := FormatFloat('0.0', FSum / FScored);
end;

function TAnalyticsService.DurationText: string;
var
  Minutes: Integer;
begin
  if FCount = 0 then Exit('—');
  Minutes := Round(FMinutes / FCount);
  Result := Format('%d ч %.2d мин', [Minutes div 60, Minutes mod 60]);
end;

end.
