unit uCinemaDesk;
interface
uses System.UITypes, System.Classes, System.SysUtils, System.Types, Winapi.Windows,
 Vcl.Controls, Vcl.Forms, Vcl.Graphics, Vcl.ExtCtrls, Vcl.ComCtrls,
 Vcl.StdCtrls, Vcl.DBCtrls, Vcl.DBGrids, Vcl.Grids, Vcl.ToolWin, Vcl.Menus, Data.DB;

// Общие цвета табличного режима и встроенных отчётов.
var
  CinemaBase, CinemaSurface, CinemaField, CinemaDivider: TColor;
  CinemaInk, CinemaMuted, CinemaAccent: TColor;

procedure CinemaModeMenu(Host:TForm; P:TPageControl; Switch:TMenuItem);
procedure CinemaWorkspace(P: TPageControl; Bar, Tools: TPanel; Grid: TDBGrid;
  Search, FieldBox, Filter, Info, Options, Toggle: TControl);
procedure CinemaDeskVisible(P:TPageControl; ShowDesk:Boolean);
procedure CinemaEditor(F: TForm);

implementation
uses Winapi.Messages, Winapi.CommCtrl;
const
  DeskColors: array[Boolean, 0..6] of TColor = (
    ($000F0C0A,$001D1815,$0026201D,$0034322E,$00FAF9F8,$00B5AFA8,$00CCE592),
    ($00F8F7F5,$00FFFFFF,$00F4F2EF,$00E5E0DB,$00241D17,$006D6053,$00596B00)
  );
var
  LightDesk:Boolean;
  Navy, Blue, Mist, Dim, Mint, Teal:TColor;

procedure SelectPalette(Light:Boolean);
begin
  LightDesk:=Light;
  CinemaBase:=DeskColors[Light,0];
  CinemaSurface:=DeskColors[Light,1];
  CinemaField:=DeskColors[Light,2];
  CinemaDivider:=DeskColors[Light,3];
  CinemaInk:=DeskColors[Light,4];
  CinemaMuted:=DeskColors[Light,5];
  CinemaAccent:=DeskColors[Light,6];
  Navy:=CinemaBase; Blue:=CinemaDivider; Mist:=CinemaSurface;
  Dim:=CinemaMuted; Mint:=CinemaAccent; Teal:=CinemaAccent
end;

function Tone(DarkValue,LightValue:TColor):TColor;
begin
  if LightDesk then Result:=LightValue else Result:=DarkValue
end;

function DeskIni:string;
var Folder:string;
begin
  Folder:=System.SysUtils.GetEnvironmentVariable('LOCALAPPDATA');
  if Folder='' then Exit('');
  Result:=IncludeTrailingPathDelimiter(Folder)+'CinemaGlassDesk.ini'
end;

function ReadLightDesk:Boolean;
var FileName:string;
begin
  FileName:=DeskIni;
  Result:=False;
  if FileName<>'' then
    Result:=GetPrivateProfileInt('Appearance','Light',0,PChar(FileName))=1
end;

procedure SaveLightDesk;
var FileName,Value:string;
begin
  FileName:=DeskIni;
  if LightDesk then Value:='1' else Value:='0';
  if FileName<>'' then
    WritePrivateProfileString('Appearance','Light',PChar(Value),PChar(FileName))
end;

type
 TDeskGridAccess=class(TDBGrid);
 TDeskControlAccess=class(TControl);
 TDeskPageAccess = class(TPageControl);
 TDesk=class(TPanel)
 private
   Original:TNotifyEvent;
   Busy, Sizing:Boolean;
   ThemeRail, ThemeCompact:TButton;
   FilmGrid:TDBGrid;
   SideToggle, EditFilm, RemoveFilm:TButton;
   DetailBox:TPanel;
   Pages:TPageControl;
   Body:TPanel;
   Rail, View, Side, Head:TPanel;
   MenuList:TListBox;
   Title,Subtitle:TLabel;
   RailFooter,CompactFooter:TPanel;
   SearchFrame:TShape;
   FindBox,SearchBtn,ClearBtn,OptionsBtn,ExportBtn,SearchNote,Quick:TControl;
   procedure ThemeCaptions;
   procedure ToggleTheme(Sender:TObject);
   procedure FitTable(Sender:TObject);
   procedure ToggleFilter(Sender:TObject);
   procedure TogglePoster(Sender:TObject);
   procedure LayoutTools(Sender:TObject);
   procedure LayoutSearch(Sender:TObject);
   procedure PaintBrand(Sender:TObject);
   procedure DrawCell(Sender:TObject; const Rect:TRect; DataCol:Integer; Column:TColumn; State:TGridDrawState);
   procedure Arrange(Sender:TObject);
   procedure Choose(Sender:TObject);
   procedure Changed(Sender:TObject);
   procedure PaintItem(Control:TWinControl; Index:Integer; R:TRect; State:TOwnerDrawState);
 end;

// Оформляем только созданные приложением элементы. Системные диалоги
// и стандартные кнопки Windows сохраняют собственную отрисовку.
type
  // Сохраняем нативную кнопку, её Action, клавиатуру и обработчики.
  TDeskButtonPaint = class(TComponent)
  private
    Target: TButton;
    Previous: TWndMethod;
    procedure DispatchMessage(var Msg: Winapi.Messages.TMessage);
    procedure PaintButton(const Draw: TNMCustomDraw);
  public
    constructor CreateFor(B: TButton);
    destructor Destroy; override;
  end;

constructor TDeskButtonPaint.CreateFor(B: TButton);
begin
  inherited Create(B);
  Target := B;
  Previous := B.WindowProc;
  B.WindowProc := DispatchMessage;
  B.Cursor := crHandPoint;
end;

destructor TDeskButtonPaint.Destroy;
begin
  if Assigned(Target) and Assigned(Previous) then Target.WindowProc := Previous;
  inherited;
end;

procedure TDeskButtonPaint.DispatchMessage(var Msg: Winapi.Messages.TMessage);
var Draw: PNMCustomDraw;
begin
  if (Msg.Msg = CN_NOTIFY) and (Msg.LParam <> 0) then
  begin
    Draw := PNMCustomDraw(Msg.LParam);
    if (Integer(Draw^.hdr.code) = Integer(NM_CUSTOMDRAW)) and (Draw^.dwDrawStage = CDDS_PREPAINT)
      and not (csDestroying in Target.ComponentState) then
    begin
      PaintButton(Draw^);
      Msg.Result := CDRF_SKIPDEFAULT;
      Exit;
    end;
  end;
  Previous(Msg);
end;

procedure TDeskButtonPaint.PaintButton(const Draw: TNMCustomDraw);
var
  Canvas: TCanvas;
  R: TRect;
  Fill, Edge, Ink: TColor;
  Saved, Radius: Integer;
  S: string;
begin
  Saved := SaveDC(Draw.hdc);
  if Saved = 0 then Exit;
  Canvas := TCanvas.Create;
  try
    Canvas.Handle := Draw.hdc;
    R := Draw.rc;
    Canvas.Brush.Color := CinemaSurface;
    if Target.Parent is TPanel then Canvas.Brush.Color := TPanel(Target.Parent).Color;
    Canvas.FillRect(R);
    S := Target.Caption;
    Ink := CinemaInk;
    Fill := CinemaField;
    Edge := CinemaDivider;
    if S = 'Удалить' then Ink := Tone($00A3A3FF,$003635A8);
    if (Draw.uItemState and CDIS_HOT) <> 0 then Fill := Tone($003C3932,$00ECE7E1);
    if Pos('Новый фильм', S) > 0 then
    begin
      Fill := CinemaAccent;
      Ink := CinemaBase;
      Edge := Fill;
    end;
    if not Target.Enabled then
    begin
      Fill := CinemaSurface;
      Ink := Tone($00877F79,$0082786D);
    end;
    if Target.Focused then Edge := CinemaAccent;
    if Target.Focused and (Fill=CinemaAccent) then Edge:=CinemaInk;
    if (Draw.uItemState and CDIS_SELECTED) <> 0 then
    begin
      Fill := Tone($00423827,$00DED7C9);
      Ink := CinemaInk;
    end;
    Canvas.Pen.Color := Edge;
    Canvas.Brush.Color := Fill;
    Radius := MulDiv(16, Target.CurrentPPI, 96);
    Canvas.RoundRect(R.Left,R.Top,R.Right,R.Bottom,Radius,Radius);
    Canvas.Font.Assign(Target.Font);
    Canvas.Font.Name := 'Segoe UI';
    Canvas.Font.Color := Ink;
    if Pos('Новый фильм', S)>0 then Canvas.Font.Style := [fsBold];
    Canvas.Brush.Style := bsClear;
    InflateRect(R,-3,0);
    Winapi.Windows.DrawText(Canvas.Handle,PChar(S),-1,R,
      DT_CENTER or DT_VCENTER or DT_SINGLELINE or DT_END_ELLIPSIS);
  finally
    Canvas.Handle := 0;
    Canvas.Free;
    RestoreDC(Draw.hdc,Saved);
  end;
end;

procedure ApplyCinemaColors(Host: TWinControl);
var
  I: Integer;
  Item: TControl;
  Surface: TShape;
begin
  if (Host is TTabSheet) and SameText(Host.Name, 'tabPractice') then
  begin
    Surface := TShape.Create(Host);
    Surface.Parent := Host;
    Surface.Brush.Color := CinemaBase;
    Surface.Pen.Style := psClear;
    Surface.Align := alClient;
    Surface.SendToBack;
  end;
  for I := 0 to Host.ControlCount - 1 do
  begin
    Item := Host.Controls[I];
    if SameText(Item.ClassName, 'TAnalyticsFrame') then Continue;
    if Item is TPanel then
    begin
      TPanel(Item).ParentBackground := False;
      TPanel(Item).Color := CinemaSurface;
      TPanel(Item).Font.Color := CinemaInk;
    end
    else if Item is TButton then
      TButton(Item).Font.Color := clBtnText
    else if Item is TDBGrid then
    begin
      TDBGrid(Item).Color := CinemaSurface;
      TDBGrid(Item).Font.Color := CinemaInk;
      TDBGrid(Item).Font.Name := 'Segoe UI';
      TDBGrid(Item).StyleElements := [];
      TDeskGridAccess(Item).DrawingStyle := gdsClassic;
      TDeskGridAccess(Item).FixedColor := CinemaField;
      TDBGrid(Item).TitleFont.Color := CinemaMuted;
    end
    else if (Item is TCustomEdit) or (Item is TCustomComboBox) or
            (Item is TDBLookupComboBox) then
    begin
      TDeskControlAccess(Item).Color := CinemaField;
      TDeskControlAccess(Item).Font.Color := CinemaInk;
    end
    else if (Item is TLabel) or (Item is TDBText) or (Item is TCustomCheckBox) then
      TDeskControlAccess(Item).Font.Color := CinemaInk;
    if Item is TGroupBox then TGroupBox(Item).Font.Color:=CinemaInk;
    if (Item is TPanel) or (Item is TTabSheet) or (Item is TFrame) or
       (Item is TScrollBox) or (Item is TPageControl) or (Item is TGroupBox) then
      ApplyCinemaColors(TWinControl(Item));
  end;
end;

function FindDesk(P:TPageControl):TDesk;
var ParentNode:TWinControl;
begin
 Result:=nil;
 ParentNode:=P.Parent;
 while ParentNode<>nil do begin
   if ParentNode is TDesk then Exit(TDesk(ParentNode));
   ParentNode:=ParentNode.Parent
 end
end;

procedure CinemaDeskVisible(P:TPageControl; ShowDesk:Boolean);
var D:TDesk;
begin
 D:=FindDesk(P);
 if D<>nil then D.Visible:=ShowDesk else P.Visible:=ShowDesk
end;

function Px(C:TControl; V:Integer):Integer;
begin Result:=MulDiv(V,C.CurrentPPI,96) end;

procedure Put(C:TControl; X,Y,W,H:Integer);
begin
 C.Align:=alNone;
 C.Anchors:=[akLeft,akTop];
 C.SetBounds(Px(C.Parent,X),Px(C.Parent,Y),Px(C.Parent,W),Px(C.Parent,H))
end;

function Box(Host:TWinControl; A:TAlign; Ink:TColor):TPanel;
begin
 Result:=TPanel.Create(Host);
 Result.BevelOuter:=bvNone;
 Result.ParentBackground:=False;
 Result.Color:=Ink;
 Result.Caption:='';
 Result.Parent:=Host;
 Result.Align:=A
end;

function Txt(Host:TWinControl; const S:string; X,Y,W,H,Size:Integer; Ink:TColor):TLabel;
begin
 Result:=TLabel.Create(Host);
 Result.Parent:=Host;
 Result.AutoSize:=False;
 Put(Result,X,Y,W,H);
 Result.Layout:=tlCenter;
 Result.Font.Name:='Segoe UI';
 Result.Font.Size:=Size;
 Result.Font.Style:=[fsBold];
 Result.Font.Color:=Ink;
 Result.Caption:=S
end;

type
 TDeskCommands=class(TButton)
 private
   Actions:TPopupMenu;
   procedure ShowCommands(Sender:TObject);
 end;

procedure TDeskCommands.ShowCommands(Sender:TObject);
var Pt:TPoint;
begin
 Pt:=ClientToScreen(Point(0,Height));
 Actions.Popup(Pt.X,Pt.Y)
end;

procedure CinemaModeMenu(Host:TForm; P:TPageControl; Switch:TMenuItem);
var
 Main:TMainMenu;
 Actions:TPopupMenu;
 Section:TMenuItem;
 I:Integer;
 D:TDesk;
 Footer:TPanel;
 procedure AddCommands(Place:TPanel);
 var K:TDeskCommands;
 begin
   K:=TDeskCommands.Create(Place);
   K.Parent:=Place;
   K.Caption:='Все команды  ⋯';
   K.Actions:=Actions;
   K.OnClick:=K.ShowCommands;
   TDeskButtonPaint.CreateFor(K);
   Put(K,12,7,146,33)
 end;
begin
 Main:=Host.Menu;
 if Main=nil then Exit;
 if Switch=nil then begin
   Switch:=TMenuItem.Create(Main);
   Switch.Enabled:=False;
   Switch.Hint:='Для кинотеатра требуется подключение к каталогу';
   Main.Items.Add(Switch)
 end;
 Switch.Caption:='Кинотеатр';
 Actions:=TPopupMenu.Create(Host);
 Actions.AutoHotkeys:=maManual;
 // Переносим сами пункты, сохраняя обработчики, Tag и доступность.
 D:=FindDesk(P);
 if D<>nil then begin
   AddCommands(D.RailFooter);
   AddCommands(D.CompactFooter);
   D.Rail.PopupMenu:=Actions
 end else begin
   Footer:=Box(Host,alBottom,Mist);
   Footer.Height:=Px(Host,46);
   AddCommands(Footer)
 end;
 for I:=Main.Items.Count-1 downto 0 do begin
   Section:=Main.Items[I];
   if Section=Switch then Continue;
   Main.Items.Remove(Section);
   Actions.Items.Insert(0,Section)
 end
end;

procedure TDesk.ThemeCaptions;
var S:string;
begin
  if LightDesk then S:='Тёмная тема' else S:='Светлая тема';
  ThemeRail.Caption:=S;
  ThemeCompact.Caption:=S
end;

procedure TDesk.ToggleTheme(Sender:TObject);
var WasLight:Boolean;

  function Remap(Value:TColor):TColor;
  var Index:Integer;
  begin
    Result:=Value;
    for Index:=0 to 6 do
      if Value=DeskColors[WasLight,Index] then
        Exit(DeskColors[LightDesk,Index])
  end;

  procedure RefreshColors(Host:TWinControl);
  var I,J:Integer; Item:TControl; C:TDeskControlAccess; G:TDeskGridAccess;
  begin
    for I:=0 to Host.ControlCount-1 do
    begin
      Item:=Host.Controls[I];
      C:=TDeskControlAccess(Item);
      if Item is TDBGrid then
      begin
        G:=TDeskGridAccess(Item);
        G.Color:=CinemaSurface;
        G.Font.Color:=CinemaInk;
        G.FixedColor:=CinemaField;
        G.TitleFont.Color:=CinemaMuted;
        G.Columns.BeginUpdate;
        try
          for J:=0 to G.Columns.Count-1 do
          begin
            G.Columns[J].Color:=CinemaSurface;
            G.Columns[J].Font.Color:=CinemaInk;
            G.Columns[J].Title.Color:=CinemaField;
            G.Columns[J].Title.Font.Color:=CinemaMuted
          end
        finally
          G.Columns.EndUpdate
        end
      end
      else if Item is TShape then
      begin
        TShape(Item).Brush.Color:=Remap(TShape(Item).Brush.Color);
        TShape(Item).Pen.Color:=Remap(TShape(Item).Pen.Color)
      end
      else if (Item is TCustomEdit) or (Item is TCustomComboBox) or
              (Item is TDBLookupComboBox) then
      begin
        C.Color:=CinemaField;
        C.Font.Color:=CinemaInk
      end
      else if Item is TCustomCheckBox then C.Font.Color:=CinemaInk
      else if (Item is TPanel) or (Item is TScrollBox) or (Item is TFrame)
           or (Item is TListBox) or (Item is TGroupBox) then
      begin
        C.Color:=Remap(C.Color);
        C.Font.Color:=Remap(C.Font.Color)
      end
      else if (Item is TLabel) or (Item is TDBText) then
        C.Font.Color:=Remap(C.Font.Color);
      if (Item is TPanel) or (Item is TTabSheet) or (Item is TFrame)
         or (Item is TScrollBox) or (Item is TPageControl) or (Item is TGroupBox) then
        RefreshColors(TWinControl(Item));
      Item.Invalidate
    end
  end;

begin
  WasLight:=LightDesk;
  SelectPalette(not WasLight);
  Color:=CinemaBase;
  RefreshColors(Self);
  MenuList.Color:=CinemaBase;
  SearchFrame.Pen.Color:=CinemaDivider;
  SearchFrame.Brush.Color:=CinemaField;
  ThemeCaptions;
  SaveLightDesk;
  Invalidate
end;

procedure TDesk.PaintBrand(Sender:TObject);
var C:TCanvas; X,Y,R:Integer;
begin
 C:=TPaintBox(Sender).Canvas;
 X:=Px(Self,17); Y:=Px(Self,19); R:=Px(Self,32);
 C.Brush.Style:=bsSolid; C.Brush.Color:=Mint; C.Pen.Color:=Mint;
 C.Polygon([Point(X,Y+R div 5),Point(X+R*3 div 10,Y+R div 5),
            Point(X+R*3 div 4,Y+R*4 div 5),Point(X+R div 2,Y+R*4 div 5)]);
 C.Polygon([Point(X+R*45 div 100,Y+R div 5),Point(X+R*3 div 4,Y+R div 5),
            Point(X+R,Y+R*3 div 5),Point(X+R*7 div 8,Y+R*4 div 5)]);
 C.Polygon([Point(X,Y+R*2 div 5),Point(X+R div 3,Y+R*4 div 5),Point(X,Y+R*4 div 5)]);
 C.Brush.Style:=bsClear;
 C.Font.Name:='Segoe UI'; C.Font.Size:=14;
 C.Font.Style:=[fsBold]; C.Font.Color:=CinemaInk;
 C.TextOut(Px(Self,59),Y+(R-C.TextHeight('A')) div 2,'CINEMA')
end;

procedure TDesk.PaintItem(Control:TWinControl; Index:Integer; R:TRect; State:TOwnerDrawState);
const
 // Segoe MDL2 Assets: видео, метка, код, база данных, диаграмма
 Glyphs:array[0..4] of Word=($E714,$E8EC,$E943,$E8F1,$E9D2);
var C:TCanvas; Active:Boolean; Glyph:Word; S:string;
begin
 if (Index<0) or (Index>=MenuList.Items.Count) then Exit;
 C:=MenuList.Canvas;
 C.Brush.Style:=bsSolid; C.Brush.Color:=Navy; C.FillRect(R);
 Active:=MenuList.ItemIndex=Index;
 InflateRect(R,-Px(Self,9),-Px(Self,3));
 if Active then begin
   C.Pen.Color:=Tone($003F4030,$00C6E6BD); C.Brush.Color:=Tone($002A2E21,$00E6F6DF);
   C.RoundRect(R.Left,R.Top,R.Right,R.Bottom,Px(Self,10),Px(Self,10))
 end;
 S:=MenuList.Items[Index];
 Glyph:=$E8A5;
 if Index<=High(Glyphs) then Glyph:=Glyphs[Index];
 C.Brush.Style:=bsClear;
 C.Font.Assign(MenuList.Font); C.Font.Name:='Segoe MDL2 Assets';
 C.Font.Size:=12; C.Font.Style:=[];
 if Active then C.Font.Color:=Mint else C.Font.Color:=CinemaMuted;
 C.TextOut(R.Left+Px(Self,10),R.Top+(R.Height-C.TextHeight('A')) div 2,string(WideChar(Glyph)));
 C.Font.Assign(MenuList.Font);
 if Active then C.Font.Color:=Mint else C.Font.Color:=CinemaMuted;
 Inc(R.Left,Px(Self,36));
 Winapi.Windows.DrawText(C.Handle,PChar(S),-1,R,DT_VCENTER or DT_SINGLELINE or DT_NOPREFIX or DT_END_ELLIPSIS)
end;

procedure TDesk.DrawCell(Sender:TObject; const Rect:TRect; DataCol:Integer;
 Column:TColumn; State:TGridDrawState);
var
 G:TDBGrid; C:TCanvas; R,Badge:TRect; Fmt:Cardinal;
 TextValue,Key:string; BG,Ink:TColor; Pad,W,H:Integer;
begin
 G:=TDBGrid(Sender);
 if Column.Field=nil then Exit;
 TextValue:=Column.Field.DisplayText;
 Key:=Column.FieldName;
 if (Key='title_year') and Assigned(Column.Field.DataSet) and
    Assigned(Column.Field.DataSet.FindField('title')) then
   TextValue:=Column.Field.DataSet.FieldByName('title').DisplayText;
 C:=G.Canvas;
 R:=Rect;
 Pad:=Px(G,8);
 BG:=CinemaSurface;
 if gdSelected in State then BG:=Tone($00333624,$00E4F5DB);
 Ink:=Dim;
 if (Key='title_year') or (Key='title') or (gdSelected in State) then Ink:=CinemaInk;
 if Trim(TextValue)='' then TextValue:='—';
 C.Brush.Style:=bsSolid; C.Brush.Color:=BG; C.FillRect(R);
 if (gdSelected in State) and (Column.Index=0) then begin
   Badge:=R; Badge.Right:=R.Left+Px(G,3);
   C.Brush.Color:=Teal; C.FillRect(Badge)
 end;
 C.Font.Assign(G.Font);
 Fmt:=DT_SINGLELINE or DT_VCENTER or DT_NOPREFIX or DT_END_ELLIPSIS;
 if (Key='rating') or (Key='genre_text') then begin
   C.Font.Size:=9;
   if Key='rating' then begin
     Ink:=Tone($0095DBFF,$00064F80); BG:=Tone($00212D36,$00C9EEFF);
     if TextValue<>'—' then TextValue:='★ '+TextValue
   end else begin Ink:=CinemaAccent; BG:=Tone($002C3020,$00D5F1CA) end;
   W:=C.TextWidth(TextValue)+2*Pad;
   if W>R.Width-Pad then W:=R.Width-Pad;
   H:=Px(G,22);
   if H>R.Height-2 then H:=R.Height-2;
   if (W>Pad) and (H>0) and (TextValue<>'') then begin
     Badge.Left:=R.Left+Pad div 2; Badge.Right:=Badge.Left+W;
     Badge.Top:=R.Top+(R.Height-H) div 2; Badge.Bottom:=Badge.Top+H;
     C.Brush.Color:=BG; C.Pen.Color:=BG;
     C.RoundRect(Badge.Left,Badge.Top,Badge.Right,Badge.Bottom,Px(G,8),Px(G,8));
     R:=Badge;
     Fmt:=Fmt or DT_CENTER
   end
 end else begin
   if (Key='title_year') or (Key='title') then C.Font.Style:=[fsBold];
   if R.Width>Pad*2 then InflateRect(R,-Pad,0);
   if (Key='release_year') or (Key='age_category') or (Key='film_format') then Fmt:=Fmt or DT_CENTER
 end;
 C.Brush.Style:=bsClear;
 C.Font.Color:=Ink;
 if R.Right>R.Left then Winapi.Windows.DrawText(C.Handle,PChar(TextValue),-1,R,Fmt);
 C.Brush.Style:=bsSolid;
 C.Brush.Color:=CinemaDivider;
 R:=Rect; R.Top:=R.Bottom-1; C.FillRect(R);
 C.Font.Assign(G.Font)
end;

procedure TDesk.Choose(Sender:TObject);
begin
 if Busy then Exit;
 if MenuList.ItemIndex<0 then Exit;
 Pages.ActivePage:=TTabSheet(MenuList.Items.Objects[MenuList.ItemIndex]);
 Changed(Pages)
end;

procedure TDesk.Changed(Sender:TObject);
begin
 Busy:=True;
 try MenuList.ItemIndex:=MenuList.Items.IndexOfObject(Pages.ActivePage) finally Busy:=False end;
 if MenuList.ItemIndex>=0 then Title.Caption:=MenuList.Items[MenuList.ItemIndex];
 case MenuList.ItemIndex of
   0: Subtitle.Caption:='Двойной щелчок — открыть фильм     ·     Shift + щелчок по заголовку — добавить сортировку';
   1: Subtitle.Caption:='Выберите жанр, чтобы увидеть связанные фильмы';
   2: Subtitle.Caption:='Учебные записи хранятся до закрытия окна';
   3: Subtitle.Caption:='Шаблоны SQL и результаты запросов';
   4: Subtitle.Caption:='Показатели коллекции и распределение фильмов';
   else Subtitle.Caption:=''
 end;
 MenuList.Invalidate;
 if Assigned(Original) then Original(Pages)
end;

procedure TDesk.Arrange(Sender:TObject);
var TopGap:Integer;
begin
 if Busy or (csDestroying in ComponentState) then Exit;
 Busy:=True;
 try
   Rail.Visible:=ClientWidth>=Px(Self,946);
   CompactFooter.Visible:=not Rail.Visible;
   Head.Visible:=Rail.Visible and (ClientHeight>Px(Self,535));
   if ClientWidth>=Px(Self,1450) then Side.Width:=Px(Self,238)
   else if ClientWidth>=Px(Self,1210) then Side.Width:=Px(Self,214)
   else if ClientWidth>=Px(Self,1060) then Side.Width:=Px(Self,208)
   else Side.Width:=Px(Self,186);
   if not Rail.Visible then Pages.SetBounds(0,0,View.ClientWidth,View.ClientHeight);
   if Rail.Visible then begin
     TopGap:=TDeskPageAccess(Pages).DisplayRect.Top;
     Pages.SetBounds(-TDeskPageAccess(Pages).DisplayRect.Left,-TopGap,
       View.ClientWidth+2*TDeskPageAccess(Pages).DisplayRect.Left,
       View.ClientHeight+TopGap+TDeskPageAccess(Pages).DisplayRect.Left)
   end;
 finally Busy:=False end
end;

procedure TDesk.FitTable(Sender: TObject);
var
  G: TDeskGridAccess;
  I, MinWidth, Available, Extra, Weight, Total, N: Integer;
  Widths, Weights: array of Integer;
  K: string;
begin
  if Sizing or (csDestroying in ComponentState) then Exit;
  G := TDeskGridAccess(Sender);
  if (csDestroying in G.ComponentState) or (G.ClientWidth < 100) or (G.Columns.Count=0) then Exit;
  Sizing := True;
  try
    Available := G.ClientWidth - Px(G, 4);
    N := G.Columns.Count;
    SetLength(Widths,N);
    SetLength(Weights,N);
    MinWidth := 0;
    Total := 0;
    for I := 0 to N-1 do
    begin
      if not G.Columns[I].Visible then Continue;
      K := LowerCase(G.Columns[I].FieldName);
      Weight := 0;
      if (K='title_year') or (K='title') then begin Widths[I]:=186; Weight:=43 end
      else if K='director' then begin Widths[I]:=126; Weight:=24 end
      else if K='country' then begin Widths[I]:=88; Weight:=21 end
      else if (K='genre_text') or (K='genre_id') then begin Widths[I]:=104; Weight:=12 end
      else if K='rating' then Widths[I]:=78
      else if K='release_year' then Widths[I]:=56
      else if K='duration_text' then Widths[I]:=110
      else if K='duration_min' then Widths[I]:=76
      else if K='age_category' then Widths[I]:=76
      else if K='film_format' then Widths[I]:=72
      else Widths[I]:=96;
      Widths[I]:=Px(G,Widths[I]);
      Inc(MinWidth,Widths[I]);
      Weights[I]:=Weight;
      Inc(Total,Weight);
    end;
    Extra:=Available-MinWidth;
    G.Columns.BeginUpdate;
    try
      for I:=0 to N-1 do
        if Widths[I]>0 then
        begin
          if (Extra>0) and (Total>0) then
            Inc(Widths[I],Integer((Int64(Extra)*Weights[I]) div Total));
          if G.Columns[I].Width<>Widths[I] then G.Columns[I].Width:=Widths[I];
        end;
    finally
      G.Columns.EndUpdate;
    end;
    if G.DefaultRowHeight<>Px(G,34) then G.DefaultRowHeight:=Px(G,34);
    if (G.RowCount>0) and (dgTitles in G.Options) then G.RowHeights[0]:=Px(G,32);
  finally
    Sizing:=False;
  end;
end;

procedure TDesk.LayoutTools(Sender:TObject);
var H,W:Integer;
begin
  if (csDestroying in ComponentState) or (csDestroying in TPanel(Sender).ComponentState) then Exit;
  W:=MulDiv(TPanel(Sender).ClientWidth,96,CurrentPPI);
  H:=48;
  if (W<662) or ((not Side.Visible) and (W<856)) then
  begin
    H:=86;
    Put(SideToggle,10,47,132,30);
    if not Side.Visible then
    begin
      if Assigned(EditFilm) then EditFilm.Top:=Px(Self,47);
      if Assigned(RemoveFilm) then RemoveFilm.Top:=Px(Self,47)
    end
  end
  else
  begin
    Put(SideToggle,520,9,132,30);
    if not Side.Visible then
    begin
      if Assigned(EditFilm) then EditFilm.Top:=Px(Self,9);
      if Assigned(RemoveFilm) then RemoveFilm.Top:=Px(Self,9)
    end
  end;
  if TPanel(Sender).Height<>Px(Self,H) then TPanel(Sender).Height:=Px(Self,H)
end;

procedure TDesk.TogglePoster(Sender:TObject);
var
  ToolsPanel:TPanel;
  W:Integer;
  procedure MoveButton(B:TButton; Host:TPanel; X,Y,Width,Height:Integer; Stretch:Boolean);
  begin
    if B=nil then Exit;
    B.Parent:=Host;
    Put(B,X,Y,Width,Height);
    if Stretch then B.Anchors:=[akLeft,akTop,akRight]
    else B.Anchors:=[akTop,akRight];
  end;
begin
  ToolsPanel:=TPanel(SideToggle.Parent);
  if Side.Visible then
  begin
    Side.Visible:=False;
    SideToggle.Caption:='Показать постер';
    W:=MulDiv(ToolsPanel.ClientWidth,96,CurrentPPI);
    MoveButton(EditFilm,ToolsPanel,W-195,9,96,30,False);
    MoveButton(RemoveFilm,ToolsPanel,W-92,9,82,30,False);
  end
  else
  begin
    Side.Visible:=True;
    SideToggle.Caption:='Скрыть постер';
    W:=MulDiv(DetailBox.ClientWidth,96,CurrentPPI);
    MoveButton(EditFilm,DetailBox,4,116,W-83,34,True);
    MoveButton(RemoveFilm,DetailBox,W-75,116,71,34,False);
  end;
  LayoutTools(ToolsPanel);
  FitTable(FilmGrid);
end;

procedure TDesk.ToggleFilter(Sender:TObject);
var C:TCheckBox;
begin
  C:=TCheckBox(TLabel(Sender).FocusControl);
  if Assigned(C) and C.Enabled then
  begin
    if C.CanFocus then C.SetFocus;
    C.Checked:=not C.Checked;
  end;
end;

procedure TDesk.LayoutSearch(Sender:TObject);
var W:Integer;
begin
 if csDestroying in ComponentState then Exit;
 W:=MulDiv(TPanel(Sender).ClientWidth,96,CurrentPPI);
 if W<720 then W:=720;
 Put(SearchFrame,150,10,W-534,32);
 Put(FindBox,161,16,W-557,21);
 if SearchBtn<>nil then Put(SearchBtn,W-375,10,74,32);
 if ClearBtn<>nil then Put(ClearBtn,W-294,10,88,32);
 Put(OptionsBtn,W-199,10,94,32);
 if ExportBtn<>nil then Put(ExportBtn,W-98,10,86,32);
 Put(SearchNote,150,55,W-378,22);
 if Quick<>nil then Put(Quick,W-218,48,70,32)
end;

procedure CinemaWorkspace(P:TPageControl; Bar, Tools:TPanel; Grid:TDBGrid;
  Search, FieldBox, Filter, Info, Options, Toggle:TControl);
var D:TDesk; I:Integer; S:string; W:TControl; Buttons:array[0..2] of TButton;
    Stage:string; FilterLabel:TLabel;
    Mark:TPaintBox;
    RailTitle,Details:TPanel; A:TDBText; B:TButton; T:TTabSheet;
 procedure Bound(const Key:string; Y,H,Size:Integer; Strong:Boolean);
 begin
   A:=TDBText.Create(Details); A.Parent:=Details; A.AutoSize:=False;
   Put(A,9,Y,MulDiv(Details.ClientWidth,96,D.CurrentPPI)-18,H); A.Anchors:=[akLeft,akTop,akRight];
   A.Font.Size:=Size; A.Font.Color:=CinemaInk;
   if Strong then A.Font.Style:=[fsBold] else A.Font.Color:=Dim;
   A.WordWrap:=True; A.DataSource:=Grid.DataSource; A.DataField:=Key
 end;
begin
 if (Grid=nil) or (Tools=nil) or (Bar=nil) then Exit;
 if (P=nil) or (Grid.Parent=nil) then
   raise Exception.Create('Cinema Desk — не создана таблица или панель вкладок.');
 D:=TDesk.Create(P.Owner);
 D.Pages:=P; D.FilmGrid:=Grid;
 for I:=0 to Grid.Parent.ControlCount-1 do begin
   W:=Grid.Parent.Controls[I];
   if (W is TPanel) and (W.Align=alRight) then D.Side:=TPanel(W)
 end;
 if D.Side=nil then begin D.Free; Exit end;
 ApplyCinemaColors(P);
 Stage:='создание боковой панели';
 try
 D.Color:=Navy; D.ParentBackground:=False; D.Parent:=P.Parent; D.Caption:=''; D.BevelOuter:=bvNone; D.Align:=alClient;
 D.Rail:=Box(D,alLeft,Navy); D.Rail.Width:=Px(D,174);
 RailTitle:=Box(D.Rail,alTop,Navy); RailTitle.Height:=Px(D,102);
 Mark:=TPaintBox.Create(RailTitle); Mark.Parent:=RailTitle;
 Mark.Align:=alTop; Mark.Height:=Px(D,66); Mark.OnPaint:=D.PaintBrand;
 Txt(RailTitle,'Табличный режим',19,70,149,24,8,CinemaMuted).BringToFront;
 D.RailFooter:=Box(D.Rail,alBottom,Navy);
 D.RailFooter.Height:=Px(D,96);
 D.CompactFooter:=Box(D,alBottom,Mist);
 D.CompactFooter.Height:=Px(D,44);
 D.CompactFooter.Visible:=False;
 D.ThemeRail:=TButton.Create(D.RailFooter);
 D.ThemeRail.Parent:=D.RailFooter;
 Put(D.ThemeRail,12,47,146,33);
 D.ThemeRail.OnClick:=D.ToggleTheme;
 TDeskButtonPaint.CreateFor(D.ThemeRail);
 D.ThemeCompact:=TButton.Create(D.CompactFooter);
 D.ThemeCompact.Parent:=D.CompactFooter;
 Put(D.ThemeCompact,168,7,146,33);
 D.ThemeCompact.OnClick:=D.ToggleTheme;
 TDeskButtonPaint.CreateFor(D.ThemeCompact);
 D.ThemeCaptions;
 D.MenuList:=TListBox.Create(D.Rail);
 with D.MenuList do begin
   Parent:=D.Rail; Align:=alClient; BorderStyle:=bsNone; Color:=Navy;
   Style:=lbOwnerDrawFixed; Font.Size:=10; Font.Style:=[fsBold];
   ItemHeight:=Px(D,47); OnDrawItem:=D.PaintItem
 end;
 for I:=0 to P.PageCount-1 do begin
   T:=P.Pages[I]; if not T.TabVisible then Continue;
   S:=T.Caption;
   if Pos('Практика',S)>0 then S:='Практика ООП';
   if S='Запросы' then S:='SQL-запросы';
   if S='Аналитика' then S:='Отчёты';
   D.MenuList.Items.AddObject(S,T)
 end;
 D.Body:=Box(D,alClient,CinemaBase);
 D.Head:=Box(D.Body,alTop,CinemaBase);
 D.Head.Height:=Px(D,69);
 D.Title:=Txt(D.Head,'',18,5,390,34,17,CinemaInk);
 D.Subtitle:=Txt(D.Head,'',19,38,745,22,9,Dim);
 D.Subtitle.Font.Style:=[];
 D.View:=Box(D.Body,alClient,Mist);
 D.View.DoubleBuffered:=True;
 Stage:='подключение вкладок';
 P.Align:=alNone; P.Parent:=D.View;
 D.Original:=P.OnChange; P.OnChange:=D.Changed;
 D.MenuList.Cursor:=crHandPoint;
 D.MenuList.OnClick:=D.Choose;
 Stage:='выбор активной вкладки';
 D.Changed(P);
 if P.Owner.FindComponent('pnlGenres') is TPanel then begin
   RailTitle:=TPanel(P.Owner.FindComponent('pnlGenres'));
   RailTitle.Width:=Px(P,282);
   Details:=Box(RailTitle,alTop,Mist);
   Details.Height:=Px(P,38);
   Txt(Details,'Справочник жанров',12,0,211,36,11,CinemaInk)
 end;
 if P.Owner.FindComponent('pnlGenreFilms') is TPanel then begin
   Details:=Box(TPanel(P.Owner.FindComponent('pnlGenreFilms')),alTop,Mist);
   Details.Height:=Px(P,38);
   Txt(Details,'Фильмы в выборке',12,0,260,36,11,CinemaInk)
 end;
 Stage:='панель поиска';
 Bar.Color:=Mist;
 Bar.BevelOuter:=bvNone;
 Bar.DoubleBuffered:=True;
 D.SearchFrame:=TShape.Create(Bar);
 D.SearchFrame.Parent:=Bar;
 D.SearchFrame.Shape:=stRoundRect;
 D.SearchFrame.Pen.Color:=CinemaDivider;
 D.SearchFrame.Brush.Color:=CinemaField;
 D.SearchFrame.SendToBack;
 TComboBox(FieldBox).StyleElements:=[];
 TEdit(Search).StyleElements:=[];
 TEdit(Search).BorderStyle:=bsNone;
 TEdit(Search).AutoSize:=False;
 TEdit(Search).Font.Size:=10;
 TEdit(Search).Color:=CinemaField;
 TEdit(Search).Font.Color:=CinemaInk;
 TComboBox(FieldBox).Color:=CinemaField;
 TComboBox(FieldBox).Font.Color:=CinemaInk;
 Bar.Height:=Px(D,90);
 D.FindBox:=Search; D.OptionsBtn:=Toggle; D.SearchNote:=Info;
 TLabel(Info).Font.Color:=Dim;
 TEdit(Search).TextHint:='Поиск по каталогу…';
 for I:=0 to Bar.ControlCount-1 do begin
   W:=Bar.Controls[I];
   if W is TToolBar then begin
     if TToolBar(W).ButtonCount=4 then begin
       TToolBar(W).Buttons[0].Visible:=False;
       TToolBar(W).Buttons[1].Visible:=False;
       D.Quick:=W
     end else W.Visible:=False
   end;
   if W is TButton then begin
     TDeskButtonPaint.CreateFor(TButton(W));
     S:=TButton(W).Caption;
     if S='Найти' then D.SearchBtn:=W;
     if S='Сбросить' then D.ClearBtn:=W;
     if S='Экспорт' then D.ExportBtn:=W
   end
 end;
 Put(FieldBox,12,14,128,28);
 Put(Filter,14,54,18,22);
 FilterLabel:=Txt(Bar,TCheckBox(Filter).Caption,36,53,108,24,9,CinemaInk);
 FilterLabel.Font.Style:=[];
 FilterLabel.FocusControl:=TCheckBox(Filter);
 FilterLabel.Cursor:=crHandPoint;
 FilterLabel.Hint:=Filter.Hint;
 FilterLabel.ShowHint:=True;
 FilterLabel.OnClick:=D.ToggleFilter;
 TCheckBox(Filter).Caption:='';
 Options.Top:=Px(D,88);
 Bar.OnResize:=D.LayoutSearch; D.LayoutSearch(Bar);
 Stage:='сортировка';
 Tools.Align:=alBottom; Tools.Height:=Px(D,48); Tools.Color:=Mist;
 for I:=0 to 2 do Buttons[I]:=nil;
 for I:=0 to Tools.ControlCount-1 do begin
   W:=Tools.Controls[I];
   if W is TLabel then W.Visible:=False;
   if W is TDBNavigator then begin
     TDBNavigator(W).Flat:=True;
     Put(W,10,9,138,30)
   end;
   if W is TComboBox then begin
     TComboBox(W).StyleElements:=[];
     TComboBox(W).Color:=CinemaField;
     TComboBox(W).Font.Color:=CinemaInk;
     Put(W,157,11,173,27)
   end;
   if W is TButton then begin
     B:=TButton(W);
     TDeskButtonPaint.CreateFor(B);
     if B.Caption='Добавить' then Buttons[0]:=B
     else if B.Caption='Изменить' then Buttons[1]:=B
     else if B.Caption='Удалить' then Buttons[2]:=B
     else Put(B,338,9,175,30)
   end
 end;
 if Assigned(Buttons[0]) then begin
   B:=Buttons[0]; B.Parent:=Bar; B.Caption:='+ Новый фильм';
   Put(B,Bar.ClientWidth*96 div D.CurrentPPI-141,48,129,32);
   B.Anchors:=[akTop,akRight]
 end;
 Grid.BorderStyle:=bsNone; Grid.Color:=CinemaSurface; Grid.Font.Color:=CinemaInk;
 Grid.Font.Size:=10; Grid.Options:=Grid.Options-[dgColLines,dgRowLines,dgIndicator];
 Grid.DefaultDrawing:=False;
 Grid.OnDrawColumnCell:=D.DrawCell;
 Grid.StyleElements:=[];
 TDeskGridAccess(Grid).ParentColor:=False;
 Grid.Color:=CinemaSurface;
 TDeskGridAccess(Grid).DrawingStyle:=gdsClassic;
 TDeskGridAccess(Grid).FixedColor:=CinemaField;
 Grid.TitleFont.Name:='Segoe UI';
 Grid.TitleFont.Size:=9;
 Grid.TitleFont.Style:=[fsBold]; Grid.TitleFont.Color:=CinemaMuted;
 Grid.Hint:='Shift + щелчок по заголовку добавляет уровень сортировки';
 Grid.ShowHint:=True;
 for I:=0 to Grid.Columns.Count-1 do begin
   S:=Grid.Columns[I].FieldName;
   Grid.Columns[I].Color:=CinemaSurface;
   Grid.Columns[I].Title.Color:=CinemaField;
   Grid.Columns[I].Title.Font.Assign(Grid.TitleFont);
   if S='title_year' then
     Grid.Columns[I].Title.Caption:='Название';
   if (S='release_year') or (S='age_category') or (S='film_format') then
     Grid.Columns[I].Title.Alignment:=taCenter;
 end;
 for I:=0 to Grid.Columns.Count-1 do
   if (Grid.Columns[I].FieldName='rating') and (I>1) then begin
     Grid.Columns[I].Index:=1;
     Break
   end;
 for I:=0 to Grid.Columns.Count-1 do
   if (Grid.Columns[I].FieldName='genre_text') and (I>2) then begin
     Grid.Columns[I].Index:=2;
     Break
   end;
 TDeskGridAccess(Grid).OnResize:=D.FitTable;
 D.FitTable(Grid);
 Stage:='панель постера';
 D.Side.Color:=CinemaSurface;
 RailTitle:=Box(D.Side,alTop,CinemaSurface); RailTitle.Height:=Px(D,33);
 Txt(RailTitle,'Выбранный фильм',8,2,159,24,9,Teal);
 for I:=0 to D.Side.ControlCount-1 do
   if D.Side.Controls[I] is TPaintBox then D.Side.Controls[I].Visible:=False;
 Details:=Box(D.Side,alBottom,CinemaSurface); Details.Height:=Px(D,166);
 Bound('title',8,42,11,True); Bound('director',51,32,9,False);
 Bound('duration_text',83,21,9,True);
 A.Anchors:=[akLeft,akTop]; A.Width:=Px(D,100);
 Bound('age_category',83,21,9,False);
 A.Anchors:=[akLeft,akTop]; A.Left:=Px(D,112); A.Width:=Px(D,44);
 A.Font.Color:=Teal;
 for I:=1 to 2 do if Assigned(Buttons[I]) then begin
   B:=Buttons[I]; B.Parent:=Details;
   if I=1 then begin
     Put(B,4,116,MulDiv(Details.ClientWidth,96,D.CurrentPPI)-83,34);
     B.Anchors:=[akTop,akLeft,akRight]
   end else begin
     Put(B,MulDiv(Details.ClientWidth,96,D.CurrentPPI)-75,116,71,34);
     B.Anchors:=[akTop,akRight]
   end
 end;
 D.DetailBox:=Details;
 D.EditFilm:=Buttons[1];
 D.RemoveFilm:=Buttons[2];
 D.SideToggle:=TButton.Create(Tools);
 D.SideToggle.Parent:=Tools;
 D.SideToggle.Caption:='Скрыть постер';
 D.SideToggle.OnClick:=D.TogglePoster;
 TDeskButtonPaint.CreateFor(D.SideToggle);
 Tools.OnResize:=D.LayoutTools; D.LayoutTools(Tools);
 Stage:='расчёт размеров';
 D.OnResize:=D.Arrange; D.Arrange(nil); D.FitTable(Grid)
 except
   on E: Exception do
   begin
     E.Message:='Cinema Desk — '+Stage+' — '+E.Message;
     raise
   end
 end
end;

procedure CinemaEditor(F:TForm);
var A:TScrollBox; Footer:TPanel; B:TControl;
 function Find(const Key:string):TControl;
 begin Result:=F.FindComponent(Key) as TControl end;
 procedure Row(N:Integer; const Key:string; X,Y,W:Integer; H:Integer=28);
 var L:TLabel;
 begin
   L:=TLabel(Find('lblField'+IntToStr(N)));
   L.Font.Size:=9; L.Font.Color:=Dim;
   Put(L,X,Y,W,19);
   Put(Find(Key),X,Y+21,W,H)
 end;
begin
 A:=TScrollBox(Find('scrollFields'));
 Footer:=TPanel(Find('pnlActions'));
 ApplyCinemaColors(F);
 F.Color:=CinemaBase;
 A.Color:=CinemaBase; Footer.Color:=Mist; Footer.ParentBackground:=False;
 Footer.BevelOuter:=bvNone; Footer.Height:=Px(F,57);
 A.DisableAlign;
 try
   Txt(A,'Обложка',20,9,194,24,9,Teal);
   Put(Find('imgPoster'),20,39,194,283);
   Put(Find('lblMissing'),20,39,194,283);
   B:=Find('btnChoosePoster'); B.Parent:=A; Put(B,20,333,194,32);
   B:=Find('btnRemovePoster'); B.Parent:=A; Put(B,20,371,194,30);
   Row(10,'dbPhoto',20,412,194);
   Row(11,'dbCreatedAt',20,469,139);
   Row(12,'dbId',164,469,50);
   Txt(A,'Основные сведения',244,6,330,32,14,CinemaInk);
   Row(0,'dbTitle',244,43,522);
   Row(1,'dbDirector',244,101,282);
   Row(2,'dbGenreId',538,101,228);
   Row(8,'dbCountry',244,159,282);
   Row(5,'dbReleaseYear',538,159,110);
   Row(6,'dbDurationMin',660,159,106);
   Txt(A,'Параметры показа',244,219,300,29,12,Teal);
   Row(3,'dbFilmFormat',244,253,153);
   Row(4,'dbAgeCategory',409,253,152);
   Row(7,'dbRating',573,253,193);
   Row(9,'dbFilmDescription',244,317,522,178);
   B:=Find('dbIsFavorite'); B.Parent:=Footer; Put(B,20,13,185,30);
   B:=Find('btnCancel'); Put(B,Footer.ClientWidth*96 div F.CurrentPPI-272,10,112,36);
   B.Anchors:=[akTop,akRight];
   B:=Find('btnSave'); Put(B,Footer.ClientWidth*96 div F.CurrentPPI-148,10,128,36);
   B.Anchors:=[akTop,akRight]
 finally A.EnableAlign end
end;

initialization
  SelectPalette(ReadLightDesk);
end.
