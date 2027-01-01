unit uAnalyticsFrame;

// По умолчанию — обычная VCL. Для варианта с TDBChart после установки
// TeeChart укажите CINEMA_TEE в Conditional defines проекта.

interface

uses
  System.Classes, System.SysUtils, System.Types, Data.DB, Data.Win.ADODB,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.ComCtrls, Vcl.StdCtrls, Vcl.ExtCtrls,
{$IFDEF CINEMA_TEE}
  VCLTee.TeEngine, VCLTee.TeeProcs, VCLTee.Chart, VCLTee.DBChart,
  VCLTee.Series,
{$ENDIF}
  uAnalyticsService;

type
{$IFNDEF CINEMA_TEE}
  TPlotItem = record
    Caption: string;
    Amount: Double;
    Ink: TColor;
  end;
  TPlotItems = array of TPlotItem;
{$ENDIF}
  TFilmRowsProvider = function: TDataSet of object;

  TAnalyticsFrame = class(TFrame)
    pnlBar: TPanel;
    cbGenre: TComboBox;
    btnRefresh: TButton;
    cbJump: TComboBox;
    scrollCharts: TScrollBox;
  private
    FData: TAnalyticsService;
    FGetRows: TFilmRowsProvider;
    FScope: TComboBox;
    FDB: TADOConnection;
    FPage: TPanel;
    FCards: array[0..3] of TPanel;
    FValues: array[0..3] of TLabel;
    FBlocks: array[1..8] of TPanel;
{$IFDEF CINEMA_TEE}
    FCharts: array[1..8] of TDBChart;
    FSeries: array[1..8] of TChartSeries;
{$ELSE}
    FCharts: array[1..8] of TPaintBox;
    FPoints: array[1..8] of TPlotItems;
    FCircle: array[1..8] of Boolean;
{$ENDIF}
    FNotes: array[1..8] of TLabel;
    FMode: TComboBox;
    FStatus: TLabel;
    FRing: TPaintBox;
    FBusy: Boolean;
    function Px(N: Integer): Integer;
    function GenreID: Integer;
    procedure AddSelectionPoints(Index: Integer);
    procedure LoadGenres;
    procedure Build;
    procedure LayoutPage(Sender: TObject);
    procedure Jump(Sender: TObject);
    procedure RefreshPage(Sender: TObject);
    procedure SwitchMode(Sender: TObject);
    procedure ClearCharts;
    procedure BuildSeries(Index: Integer; Pie: Boolean = False);
    procedure AddPoint(Index: Integer; Amount: Double; const ACaption: string; Ink: TColor);
{$IFNDEF CINEMA_TEE}
    procedure PaintPlot(Sender: TObject);
{$ENDIF}
    procedure Render;
    procedure DrawRing(Sender: TObject);
  protected
    function DoMouseWheel(Shift: TShiftState; WheelDelta: Integer;
      MousePos: TPoint): Boolean; override;
  public
    destructor Destroy; override;
    class procedure Attach(Pages: TPageControl; Connection: TADOConnection;
  GetRows: TFilmRowsProvider); static;
  end;

implementation

uses System.Math, Vcl.Dialogs, uCinemaDesk;

{$R *.dfm}

const
  Names: array[1..8] of string = ('Фильмы по жанрам', 'Доля жанров',
    'Средний рейтинг по жанрам', 'Фильмы по годам выпуска',
    'Распределение оценок', 'Фильмы по странам',
    'Возрастные категории', 'Топ-10 режиссёров');
  Stats: array[0..3] of string = ('Фильмов', 'Жанров в справочнике',
    'Средний рейтинг', 'Средняя длительность');
  Palette: array[0..8] of TColor = ($00D1DC82, $00FFAAA7, $0087ACF9,
    $00FFD28D, $00BF95ED, $007DD3EF, $00FFA2C4, $00BBA89F, $007DA1CC);

function TAnalyticsFrame.Px(N: Integer): Integer;
begin
  Result := (N * CurrentPPI + 48) div 96;
end;

class procedure TAnalyticsFrame.Attach(Pages: TPageControl; Connection: TADOConnection;
  GetRows: TFilmRowsProvider);
var
  Tab: TTabSheet;
  View: TAnalyticsFrame;
begin
  Tab := TTabSheet.Create(Pages);
  try
    Tab.Caption := 'Аналитика';
    Tab.PageControl := Pages;
    View := TAnalyticsFrame.Create(Tab);
    View.Parent := Tab;
    View.Align := alClient;
    View.FDB := Connection;
    View.FGetRows := GetRows;
    View.FData := TAnalyticsService.Create(Connection);
    View.Build;
    Tab.OnShow := View.RefreshPage;
  except
    on E: Exception do
    begin
      Tab.Free;
      ShowMessage('Не удалось создать вкладку аналитики. ' + E.Message);
    end;
  end;
end;

destructor TAnalyticsFrame.Destroy;
var
  Service: TAnalyticsService;
begin
  FBusy := True;
  Service := FData;
  // Сначала VCL удаляет диаграммы и их привязки, затем освобождается запрос.
  try
    inherited Destroy;
  finally
    Service.Free;
  end;
end;

procedure TAnalyticsFrame.Build;
var
  I: Integer;
  L: TLabel;
  function PanelFor(Host: TWinControl): TPanel;
  begin
    Result := TPanel.Create(Self);
    Result.Parent := Host;
    Result.BevelOuter := bvNone;
    Result.ParentBackground := False;
    Result.Color := CinemaSurface;
    Result.Caption := '';
  end;
begin
  pnlBar.Color := CinemaSurface;
  scrollCharts.Color := CinemaBase;
  FScope := TComboBox.Create(Self);
  FScope.Parent := pnlBar;
  FScope.Style := csDropDownList;
  FScope.Items.Add('Текущая выборка');
  FScope.Items.Add('Весь каталог');
  FScope.ItemIndex := 0;
  FScope.Hint := 'Источник данных для всех восьми диаграмм';
  FScope.ShowHint := True;
  FScope.SetBounds(Px(12), Px(13), Px(161), Px(26));
  cbGenre.SetBounds(Px(181), Px(13), Px(150), Px(26));
  btnRefresh.SetBounds(Px(339), Px(9), Px(100), Px(32));
  cbJump.SetBounds(Px(447), Px(13), Px(274), Px(26));
  FScope.TabOrder := 0;
  FScope.OnChange := RefreshPage;
  FPage := PanelFor(scrollCharts);
  FPage.Color := CinemaBase;
  FPage.Left := 0;
  FPage.Top := 0;
  FStatus := TLabel.Create(Self);
  FStatus.Parent := FPage;
  FStatus.AutoSize := False;
  FStatus.Font.Color := CinemaMuted;
  for I := 0 to 3 do
  begin
    FCards[I] := PanelFor(FPage);
    L := TLabel.Create(Self);
    L.Parent := FCards[I];
    L.SetBounds(Px(10), Px(10), Px(150), Px(20));
    L.Font.Size := 9;
    L.Font.Color := CinemaMuted;
    L.Caption := Stats[I];
    FValues[I] := TLabel.Create(Self);
    L := FValues[I];
    L.Parent := FCards[I];
    L.SetBounds(Px(10), Px(33), Px(145), Px(34));
    L.Font.Size := 16;
    L.Font.Style := [fsBold];
    L.Font.Color := CinemaAccent;
    L.Caption := '—';
  end;
  cbJump.Items.Add('К показателям');
  for I := 1 to 8 do
  begin
    cbJump.Items.Add(IntToStr(I) + '. ' + Names[I]);
    FBlocks[I] := PanelFor(FPage);
    L := TLabel.Create(Self);
    L.Parent := FBlocks[I];
    L.SetBounds(Px(14), Px(14), Px(410), Px(26));
    L.Caption := cbJump.Items[I];
    L.Font.Size := 12;
    L.Font.Style := [fsBold];
    L.Font.Color := CinemaInk;
    FNotes[I] := TLabel.Create(Self);
    FNotes[I].Parent := FBlocks[I];
    FNotes[I].AutoSize := False;
    FNotes[I].WordWrap := True;
    FNotes[I].Font.Color := CinemaMuted;
    if I = 7 then
    begin
      FRing := TPaintBox.Create(Self);
      FRing.Parent := FBlocks[I];
      FRing.OnPaint := DrawRing;
      Continue;
    end;
{$IFDEF CINEMA_TEE}
    FCharts[I] := TDBChart.Create(Self);
    with FCharts[I] do
    begin
      Parent := FBlocks[I];
      View3D := False;
      BevelOuter := bvNone;
      Color := CinemaSurface;
      Title.Visible := False;
      Legend.Visible := False;
      if not (I in [3, 6]) then
      begin
        LeftAxis.AutomaticMinimum := False;
        LeftAxis.Minimum := 0;
      end;
      if I = 1 then BottomAxis.LabelsAngle := 30;
    end;
{$ELSE}
    FCharts[I] := TPaintBox.Create(Self);
    FCharts[I].Parent := FBlocks[I];
    FCharts[I].Tag := I;
    FCharts[I].OnPaint := PaintPlot;
{$ENDIF}
  end;
  FMode := TComboBox.Create(Self);
  FMode.Parent := FBlocks[1];
  FMode.Style := csDropDownList;
  FMode.Items.Add('Столбцы');
  FMode.Items.Add('Круг');
  FMode.ItemIndex := 0;
  FMode.OnChange := SwitchMode;
  cbJump.ItemIndex := 0;
  cbJump.OnChange := Jump;
  btnRefresh.OnClick := RefreshPage;
  cbGenre.OnChange := RefreshPage;
  scrollCharts.OnResize := LayoutPage;
  LayoutPage(nil);
end;

procedure TAnalyticsFrame.LayoutPage(Sender: TObject);
var
  I, W, Gap, CardW, Y, H: Integer;
begin
  if (csDestroying in ComponentState) or not Assigned(FMode) then Exit;
  Gap := Px(12);
  W := scrollCharts.ClientWidth - 2 * Gap;
  if W < Px(450) then Exit;
  CardW := (W - 3 * Gap) div 4;
  if FPage.Width <> scrollCharts.ClientWidth then FPage.Width := scrollCharts.ClientWidth;
  FPage.Height := Px(120 + 8 * 358 + 72);
  for I := 0 to 3 do FCards[I].SetBounds(Gap + I * (CardW + Gap), Gap, CardW, Px(76));
  FStatus.SetBounds(Gap, Px(94), W, Px(24));
  H := Px(344);
  for I := 1 to 8 do
  begin
    Y := Px(120 + (I - 1) * 358);
    if I = 8 then H := Px(416);
    FBlocks[I].SetBounds(Gap, Y, W, H);
    FNotes[I].SetBounds(Gap, Px(300), W - Gap * 2, H - Px(302));
    if I = 7 then FRing.SetBounds(Gap, Px(44), W - Gap * 2, Px(246))
    else FCharts[I].SetBounds(Gap, Px(44), W - Gap * 2, Px(246));
  end;
  FMode.SetBounds(W - Px(160), Px(10), Px(146), Px(26));
end;

function TAnalyticsFrame.DoMouseWheel(Shift: TShiftState; WheelDelta: Integer;
  MousePos: TPoint): Boolean;
begin
  with scrollCharts.VertScrollBar do Position := Position - WheelDelta * Px(72) div 120;
  Result := True;
end;

procedure TAnalyticsFrame.Jump(Sender: TObject);
var
  I: Integer;
begin
  I := cbJump.ItemIndex;
  if I < 1 then scrollCharts.VertScrollBar.Position := 0
  else scrollCharts.VertScrollBar.Position := FBlocks[I].Top - Px(6);
end;

function TAnalyticsFrame.GenreID: Integer;
begin
  Result := 0;
  if cbGenre.ItemIndex > 0 then
    Result := Integer(NativeInt(cbGenre.Items.Objects[cbGenre.ItemIndex]));
end;

procedure TAnalyticsFrame.LoadGenres;
var
  Q: TADOQuery;
  Old, ID, Index: Integer;
begin
  Old := GenreID;
  Q := TADOQuery.Create(nil);
  try
    Q.Connection := FDB;
    Q.LockType := ltReadOnly;
    Q.SQL.Text := 'SELECT [id], [genre_name] FROM [Genres] ORDER BY [genre_name]';
    Q.Open;
    cbGenre.Items.BeginUpdate;
    try
      cbGenre.Items.Clear;
      cbGenre.Items.Add('Все жанры');
      Index := 0;
      while not Q.Eof do
      begin
        ID := Q.FieldByName('id').AsInteger;
        cbGenre.Items.AddObject(Q.FieldByName('genre_name').AsString, TObject(NativeInt(ID)));
        if ID = Old then Index := cbGenre.Items.Count - 1;
        Q.Next;
      end;
      cbGenre.ItemIndex := Index;
    finally
      cbGenre.Items.EndUpdate;
    end;
  finally
    Q.Free;
  end;
end;

procedure TAnalyticsFrame.ClearCharts;
var
  I: Integer;
begin
  for I := 1 to 8 do
  begin
{$IFDEF CINEMA_TEE}
    FreeAndNil(FSeries[I]);
{$ELSE}
    FPoints[I] := nil;
{$ENDIF}
    FNotes[I].Caption := '';
    if I = 7 then FRing.Visible := False else FCharts[I].Visible := False;
  end;
  for I := 0 to 3 do FValues[I].Caption := '—';
end;

procedure TAnalyticsFrame.AddSelectionPoints(Index: Integer);
var
  Item: TGenreStat;
begin
  for Item in FData.SelectionGroups do
    if Index <> 3 then
      AddPoint(Index, Item.Total, Item.Caption, Palette[0])
    else if Item.Scored > 0 then
      AddPoint(Index, Item.Sum / Item.Scored, Item.Caption, Palette[1]);
end;

{$IFDEF CINEMA_TEE}
procedure TAnalyticsFrame.BuildSeries(Index: Integer; Pie: Boolean);
var
  C: TDBChart;
  S: TChartSeries;
begin
  C := FCharts[Index];
  FreeAndNil(FSeries[Index]);
  if Pie then S := TPieSeries.Create(C)
  else
    case Index of
      3, 6: S := THorizBarSeries.Create(C);
      4: S := TLineSeries.Create(C);
    else
      S := TBarSeries.Create(C);
    end;
  FSeries[Index] := S;
  S.ParentChart := C;
  C.Legend.Visible := Pie;
  S.Marks.Visible := True;
  S.SeriesColor := Palette[0];
  if Pie then
  begin
    S.ColorEachPoint := True;
    S.Marks.Style := smsPercent;
  end
  else S.Marks.Style := smsValue;
  if (Index in [1, 2]) and (FScope.ItemIndex = 0) then
    AddSelectionPoints(Index)
  else if Index in [1, 2] then
  begin
    // DBChart получает имена и значения прямо из итогового запроса Access.
    S.XLabelsSource := 'genre_label';
    S.YValues.ValueSource := 'film_total';
    S.DataSource := FData.Groups;
    S.CheckDataSource;
  end;
  C.Visible := True;
end;

{$ENDIF}
{$IFNDEF CINEMA_TEE}
procedure TAnalyticsFrame.BuildSeries(Index: Integer; Pie: Boolean);
var
  Q: TADOQuery;
begin
  SetLength(FPoints[Index], 0);
  FCircle[Index] := Pie;
  if (Index in [1, 2]) and (FScope.ItemIndex = 0) then
    AddSelectionPoints(Index)
  else if Index in [1, 2] then
  begin
    Q := FData.Groups;
    Q.First;
    while not Q.Eof do
    begin
      AddPoint(Index, Q.FieldByName('film_total').AsInteger,
        Q.FieldByName('genre_label').AsString, Palette[0]);
      Q.Next;
    end;
    Q.First;
  end;
  FCharts[Index].Visible := True;
  FCharts[Index].Invalidate;
end;

// Рисование читает только локальные значения. Курсор ADO остаётся на месте.
procedure TAnalyticsFrame.PaintPlot(Sender: TObject);
var
  Box: TPaintBox;
  C: TCanvas;
  Items: TPlotItems;
  Index, N, I, W, H, X, Y, LastX, LastY, RowH, BarW, AxisY, L, R, K,
    Radius, Steps, CX, CY, LabelY, Gap, PlotWidth, ValueWidth: Integer;
  TopValue, Total, Angle, StartA, EndA: Double;
  Points: array of TPoint;
  S: string;

  procedure TextAt(AX, AY: Integer; const CaptionText: string; MaxW: Integer);
  var
    T: string;
  begin
    if MaxW <= 0 then Exit;
    T := CaptionText;
    if C.TextWidth(T) > MaxW then
    begin
      while (Length(T) > 0) and (C.TextWidth(T + '…') > MaxW) do
        Delete(T, Length(T), 1);
      T := T + '…';
    end;
    C.TextOut(AX, AY, T);
  end;

  procedure CenterAt(AX, AY: Integer; const CaptionText: string);
  begin
    C.TextOut(AX - C.TextWidth(CaptionText) div 2, AY, CaptionText);
  end;

  procedure FillArea(X1, Y1, X2, Y2: Integer; Ink: TColor);
  begin
    C.Brush.Style := bsSolid;
    C.Brush.Color := Ink;
    C.FillRect(Rect(X1, Y1, X2, Y2));
    C.Brush.Style := bsClear;
  end;

begin
  if csDestroying in ComponentState then Exit;
  Box := TPaintBox(Sender);
  Index := Integer(Box.Tag);
  Items := FPoints[Index];
  N := Length(Items);
  W := Box.Width;
  H := Box.Height;
  C := Box.Canvas;
  FillArea(0, 0, W, H, CinemaSurface);
  if (N = 0) or (W < 100) or (H < 50) then Exit;
  C.Font.Assign(Font);
  C.Font.Size := 9;
  C.Font.Color := CinemaInk;
  Gap := Px(6);
  TopValue := 1;
  Total := 0;
  for I := 0 to N - 1 do
  begin
    Total := Total + Items[I].Amount;
    if Items[I].Amount > TopValue then TopValue := Items[I].Amount;
  end;

  if FCircle[Index] then
  begin
    if Total <= 0 then Exit;
    CX := W div 4;
    CY := H div 2;
    Radius := Min(CY - Gap, CX - Gap);
    StartA := -Pi / 2;
    RowH := Min(Px(25), H div N);
    for I := 0 to N - 1 do
    begin
      EndA := StartA + 2 * Pi * Items[I].Amount / Total;
      if Items[I].Amount > 0 then
      begin
        Steps := Max(2, Ceil(64 * (EndA - StartA)));
        SetLength(Points, Steps + 2);
        Points[0] := Point(CX, CY);
        for K := 0 to Steps do
        begin
          Angle := StartA + (EndA - StartA) * K / Steps;
          Points[K + 1] := Point(CX + Round(Radius * Cos(Angle)),
            CY + Round(Radius * Sin(Angle)));
        end;
        C.Brush.Style := bsSolid;
        C.Brush.Color := Palette[I mod 9];
        C.Pen.Color := C.Brush.Color;
        C.Polygon(Points);
      end;
      StartA := EndA;
      Y := (H - RowH * N) div 2 + I * RowH + (RowH - C.TextHeight('0')) div 2;
      X := W div 2;
      FillArea(X, Y, X + Px(12), Y + Px(12), Palette[I mod 9]);
      S := Format('%s   %d   (%.1f%%)', [Items[I].Caption,
        Round(Items[I].Amount), 100.0 * Items[I].Amount / Total]);
      TextAt(X + Px(20), Y, S, W - X - Px(22));
    end;
    Exit;
  end;

  if Index in [3, 6] then
  begin
    if Index = 3 then TopValue := 10;
    RowH := Min(Px(38), H div N);
    L := Min(W div 3, Px(190));
    ValueWidth := Px(56);
    PlotWidth := W - L - ValueWidth;
    for I := 0 to N - 1 do
    begin
      CY := I * RowH + RowH div 2;
      Y := CY - C.TextHeight('0') div 2;
      TextAt(0, Y, Items[I].Caption, L - Gap);
      BarW := Max(1, RowH div 4);
      FillArea(L, CY - BarW, L + PlotWidth, CY + BarW, CinemaDivider);
      R := L + Round(PlotWidth * Items[I].Amount / TopValue);
      if R > L then FillArea(L, CY - BarW, R, CY + BarW, Items[I].Ink);
      if Index = 3 then S := FormatFloat('0.0', Items[I].Amount)
      else S := FormatFloat('0', Items[I].Amount);
      TextAt(W - ValueWidth + Gap, Y, S, ValueWidth - Gap);
    end;
    Exit;
  end;

  AxisY := H - Px(46);
  for K := 0 to 4 do
  begin
    Y := AxisY - K * (AxisY - Px(27)) div 4;
    FillArea(0, Y, W, Y + 1, CinemaDivider);
  end;
  LastX := 0;
  LastY := 0;
  for I := 0 to N - 1 do
  begin
    L := I * W div N;
    R := (I + 1) * W div N;
    X := (L + R) div 2;
    Y := AxisY - Round((AxisY - Px(27)) * Items[I].Amount / TopValue);
    if Index = 4 then
    begin
      C.Pen.Color := Palette[0];
      C.Pen.Width := Px(2);
      if I > 0 then
      begin
        C.MoveTo(LastX, LastY);
        C.LineTo(X, Y);
      end;
      C.Brush.Style := bsSolid;
      C.Brush.Color := Palette[0];
      C.Ellipse(X - Gap, Y - Gap, X + Gap, Y + Gap);
      C.Brush.Style := bsClear;
      C.Pen.Width := 1;
      LastX := X;
      LastY := Y;
    end
    else
    begin
      BarW := Min(Px(36), (R - L) div 4);
      if Y < AxisY then FillArea(X - BarW, Y, X + BarW, AxisY, Items[I].Ink);
    end;
    CenterAt(X, Y - Px(24), FormatFloat('0', Items[I].Amount));
    LabelY := AxisY + Gap;
    if (Index = 1) and Odd(I) then Inc(LabelY, Px(18));
    CenterAt(X, LabelY, Items[I].Caption);
  end;
end;
{$ENDIF}

procedure TAnalyticsFrame.AddPoint(Index: Integer; Amount: Double;
  const ACaption: string; Ink: TColor);
{$IFNDEF CINEMA_TEE}
var
  N: Integer;
{$ENDIF}
begin
{$IFDEF CINEMA_TEE}
  FSeries[Index].Add(Amount, ACaption, Ink);
{$ELSE}
  N := Length(FPoints[Index]);
  SetLength(FPoints[Index], N + 1);
  FPoints[Index][N].Caption := ACaption;
  FPoints[Index][N].Amount := Amount;
  FPoints[Index][N].Ink := Ink;
{$ENDIF}
end;

procedure TAnalyticsFrame.SwitchMode(Sender: TObject);
begin
  if FBusy or not FMode.Enabled then Exit;
  try
    BuildSeries(1, FMode.ItemIndex = 1);
  except
    on E: Exception do ShowMessage('Не удалось изменить диаграмму. ' + E.Message);
  end;
end;

procedure TAnalyticsFrame.Render;
var
  I, N: Integer;
  Labels, BinName: string;
  Q: TADOQuery;
  procedure Put(Index: Integer; const Values: TMetrics);
  var K: Integer;
  begin
    for K := 0 to High(Values) do
      AddPoint(Index, Values[K].Value, Values[K].Caption, Palette[1]);
  end;
begin
  FValues[0].Caption := IntToStr(FData.FilmCount);
  FValues[1].Caption := IntToStr(cbGenre.Items.Count - 1);
  FValues[2].Caption := FData.AverageText;
  FValues[3].Caption := FData.DurationText;
  FStatus.Caption := Format('%s   |   %s   |   Оценок: %d   |   Обновлено %s',
    [FScope.Text, cbGenre.Text, FData.ScoreCount, FormatDateTime('hh:nn:ss', Now)]);
  FMode.Enabled := FData.FilmCount > 0;
  if FData.FilmCount = 0 then
  begin
    for I := 1 to 8 do FNotes[I].Caption := 'Нет фильмов для выбранных условий.';
    Exit;
  end;
  BuildSeries(1, FMode.ItemIndex = 1);
  BuildSeries(2, True);
  FNotes[1].Caption := 'Сумма по жанрам совпадает с числом фильмов в выборке.';
  FNotes[2].Caption := 'Доля каждого жанра в выбранном каталоге.';
  if FData.ScoreCount > 0 then
  begin
    BuildSeries(3);
{$IFDEF CINEMA_TEE}
    FSeries[3].ValueFormat := '0.0';
    FCharts[3].BottomAxis.SetMinMax(0, 10);
{$ENDIF}
    if FScope.ItemIndex = 0 then
      AddSelectionPoints(3)
    else
    begin
      Q := FData.Groups;
      Q.First;
      while not Q.Eof do
      begin
        if not Q.FieldByName('mean_score').IsNull then
          AddPoint(3, Q.FieldByName('mean_score').AsFloat,
            Q.FieldByName('genre_label').AsString, Palette[1]);
        Q.Next;
      end;
      Q.First;
    end;
    FNotes[3].Caption := 'Показаны жанры с оценками. Нулевой рейтинг учитывается.';
    BuildSeries(5);
    for I := 0 to 9 do
    begin
      BinName := IntToStr(I) + '–' + IntToStr(I + 1);
      AddPoint(5, FData.Histogram[I], BinName, Palette[0]);
    end;
    FNotes[5].Caption := 'Интервалы включают левую границу. Последний включает и оценку 10.';
  end
  else
  begin
    FNotes[3].Caption := 'Нет фильмов с оценкой.';
    FNotes[5].Caption := FNotes[3].Caption;
  end;
  BuildSeries(4);
{$IFDEF CINEMA_TEE}
  TLineSeries(FSeries[4]).Pointer.Visible := True;
{$ENDIF}
  Put(4, FData.Years);
  if Length(FData.Years) = 1 then
    FNotes[4].Caption := 'В выборке только один год выпуска. На графике одна точка.'
  else FNotes[4].Caption := 'Годы выпуска, представленные в выборке.';
  BuildSeries(6);
  Put(6, FData.Countries);
  FNotes[6].Caption := 'Страны совместного производства учитываются отдельно, по одному разу на фильм.';
  FRing.Visible := True;
  FRing.Invalidate;
  FNotes[7].Caption := 'Возрастная категория указана в карточке фильма.';
  BuildSeries(8);
  N := Min(10, Length(FData.Directors));
  Labels := '';
  for I := 0 to N - 1 do
  begin
    AddPoint(8, FData.Directors[I].Value, IntToStr(I + 1), Palette[0]);
    if I > 0 then Labels := Labels + '   ';
    Labels := Labels + IntToStr(I + 1) + '. ' + FData.Directors[I].Caption;
  end;
  FNotes[8].Caption := Labels;
  FNotes[8].Hint := Labels;
  FNotes[8].ShowHint := True;
end;

procedure TAnalyticsFrame.RefreshPage(Sender: TObject);
var
  I: Integer;
begin
  if FBusy then Exit;
  FBusy := True;
  try
    try
      ClearCharts;
      FMode.Enabled := False;
      if Sender <> cbGenre then LoadGenres;
      // При входе показываем ровно ту выборку, которую видит пользователь.
      // Изменение жанра внутри вкладки не изменяет каталог.
      if Sender is TTabSheet then
      begin
        FScope.ItemIndex := 0;
        cbGenre.ItemIndex := 0;
      end;
      if FScope.ItemIndex = 0 then
        FData.LoadSelection(FGetRows(), GenreID, cbGenre.Items)
      else
        FData.Load(GenreID);
      Render;
      LayoutPage(nil);
    except
      on E: Exception do
      begin
        ClearCharts;
        FMode.Enabled := False;
        FStatus.Caption := 'Не удалось обновить данные. Нажмите «Обновить».';
        MessageDlg('Ошибка аналитики.' + sLineBreak + E.Message, mtError, [mbOK], 0);
      end;
    end;
  finally
    FBusy := False;
    FRing.Invalidate;
    for I := 1 to 8 do
      if Assigned(FCharts[I]) then FCharts[I].Invalidate;
  end;
end;

// Кольцо рисуем на Canvas. Отдельный модуль TeeDonut не требуется.
procedure TAnalyticsFrame.DrawRing(Sender: TObject);
var
  C: TCanvas;
  X, Y, R, I, K, Steps, LineY: Integer;
  A, B, Angle: Double;
  Points: array of TPoint;
begin
  if FBusy or (csDestroying in ComponentState) then Exit;
  if FData.FilmCount = 0 then Exit;
  C := FRing.Canvas;
  C.Brush.Color := CinemaSurface;
  C.FillRect(FRing.ClientRect);
  X := FRing.Width div 3;
  Y := FRing.Height div 2;
  R := Min(Y - Px(10), FRing.Width div 5);
  if R <= 0 then Exit;
  A := -Pi / 2;
  C.Font.Assign(Font);
  C.Font.Color := CinemaInk;
  for I := 0 to High(FData.Ages) do
  begin
    B := A + 2 * Pi * FData.Ages[I].Value / FData.FilmCount;
    Steps := Max(2, Ceil((B - A) * 64));
    SetLength(Points, Steps + 2);
    Points[0] := Point(X, Y);
    for K := 0 to Steps do
    begin
      Angle := A + (B - A) * K / Steps;
      Points[K + 1] := Point(X + Round(R * Cos(Angle)), Y + Round(R * Sin(Angle)));
    end;
    C.Brush.Color := Palette[I mod 9];
    C.Pen.Color := C.Brush.Color;
    C.Polygon(Points);
    A := B;
    LineY := Px(10) + I * Px(25);
    C.FillRect(Rect(FRing.Width * 3 div 5, LineY, FRing.Width * 3 div 5 + Px(12), LineY + Px(12)));
    C.Brush.Color := CinemaSurface;
    C.TextOut(FRing.Width * 3 div 5 + Px(22), LineY - Px(2),
      Format('%s   %d   (%.1f%%)', [FData.Ages[I].Caption, FData.Ages[I].Value,
        100.0 * FData.Ages[I].Value / FData.FilmCount]));
  end;
  R := R * 3 div 5;
  C.Pen.Color := CinemaSurface;
  C.Brush.Color := CinemaSurface;
  C.Ellipse(X - R, Y - R, X + R, Y + R);
  C.Font.Size := 17;
  C.Font.Style := [fsBold];
  C.TextOut(X - C.TextWidth(FValues[0].Caption) div 2,
    Y - C.TextHeight('0') div 2, FValues[0].Caption);
end;

end.
