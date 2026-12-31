unit uCinemaDesk;
interface
uses System.UITypes, System.Classes, System.SysUtils, System.Types, Winapi.Windows,
 Vcl.Controls, Vcl.Forms, Vcl.Graphics, Vcl.ExtCtrls, Vcl.ComCtrls,
 Vcl.StdCtrls, Vcl.DBCtrls, Vcl.DBGrids, Vcl.Grids, Vcl.ToolWin, Vcl.Menus, Data.DB;

procedure CinemaModeMenu(Host:TForm; P:TPageControl; Switch:TMenuItem);
procedure CinemaWorkspace(P: TPageControl; Bar, Tools: TPanel; Grid: TDBGrid;
  Search, FieldBox, Filter, Info, Options, Toggle: TControl);
procedure CinemaDeskVisible(P:TPageControl; ShowDesk:Boolean);
procedure CinemaEditor(F: TForm);

implementation
const
 Navy=$002B1B10; Blue=$0050441B; Mist=$00FAF7F4; Dim=$006D5342;
 Mint=$00D8E872; Teal=$00787308;

type
 TDeskGridAccess=class(TDBGrid);
 TDeskPageAccess = class(TPageControl);
 TDesk=class(TPanel)
 private
   Original:TNotifyEvent;
   Busy:Boolean;
   Pages:TPageControl;
   Body:TPanel;
   Rail, View, Side, Head:TPanel;
   MenuList:TListBox;
   Title,Subtitle:TLabel;
   RailFooter,CompactFooter:TPanel;
   FindBox,SearchBtn,ClearBtn,OptionsBtn,ExportBtn,SearchNote,Quick:TControl;
   procedure LayoutSearch(Sender:TObject);
   procedure PaintBrand(Sender:TObject);
   procedure DrawCell(Sender:TObject; const Rect:TRect; DataCol:Integer; Column:TColumn; State:TGridDrawState);
   procedure Arrange(Sender:TObject);
   procedure Choose(Sender:TObject);
   procedure Changed(Sender:TObject);
   procedure PaintItem(Control:TWinControl; Index:Integer; R:TRect; State:TOwnerDrawState);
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
   K.Cursor:=crHandPoint;
   Put(K,12,7,146,33)
 end;
begin
 Main:=Host.Menu;
 if Main=nil then Exit;
 if Switch=nil then begin
   Switch:=TMenuItem.Create(Main);
   Switch.Enabled:=False;
   Switch.Hint:='Для Glass требуется подключение к каталогу';
   Main.Items.Add(Switch)
 end;
 Switch.Caption:='Glass';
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

procedure TDesk.PaintBrand(Sender:TObject);
var C:TCanvas; X,Y,R:Integer;
begin
 C:=TPaintBox(Sender).Canvas;
 X:=Px(Self,17); Y:=Px(Self,19); R:=Px(Self,32);
 C.Brush.Style:=bsSolid; C.Brush.Color:=Mint; C.Pen.Color:=Mint;
 C.RoundRect(X,Y,X+R,Y+R,Px(Self,17),Px(Self,17));
 C.Pen.Color:=Navy; C.Brush.Color:=Navy;
 C.Polygon([Point(X+R*3 div 8,Y+R div 4),Point(X+R*3 div 8,Y+R*3 div 4),
            Point(X+R*3 div 4,Y+R div 2)]);
 C.Brush.Style:=bsClear;
 C.Font.Name:='Segoe UI'; C.Font.Size:=14;
 C.Font.Style:=[fsBold]; C.Font.Color:=clWhite;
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
   C.Pen.Color:=Blue; C.Brush.Color:=Blue;
   C.RoundRect(R.Left,R.Top,R.Right,R.Bottom,Px(Self,16),Px(Self,16))
 end;
 S:=MenuList.Items[Index];
 Glyph:=$E8A5;
 if Index<=High(Glyphs) then Glyph:=Glyphs[Index];
 C.Brush.Style:=bsClear;
 C.Font.Assign(MenuList.Font); C.Font.Name:='Segoe MDL2 Assets';
 C.Font.Size:=12; C.Font.Style:=[];
 if Active then C.Font.Color:=Mint else C.Font.Color:=$00C6AB95;
 C.TextOut(R.Left+Px(Self,10),R.Top+(R.Height-C.TextHeight('A')) div 2,string(WideChar(Glyph)));
 C.Font.Assign(MenuList.Font);
 if Active then C.Font.Color:=clWhite else C.Font.Color:=$00E4D7C9;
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
 C:=G.Canvas;
 R:=Rect;
 Pad:=Px(G,8);
 BG:=clWhite;
 if gdSelected in State then BG:=$00F8F6DA;
 Ink:=Dim;
 if (Key='title_year') or (Key='title') then Ink:=Navy;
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
     Ink:=$00495694; BG:=$00CDEEFF;
     if TextValue<>'' then TextValue:='★ '+TextValue
   end else begin Ink:=$0080573D; BG:=$00FFEFEB end;
   W:=C.TextWidth(TextValue)+2*Pad;
   if W>R.Width-Pad then W:=R.Width-Pad;
   H:=Px(G,21);
   if H>R.Height-2 then H:=R.Height-2;
   if (W>Pad) and (H>0) and (TextValue<>'') then begin
     Badge.Left:=R.Left+Pad div 2; Badge.Right:=Badge.Left+W;
     Badge.Top:=R.Top+(R.Height-H) div 2; Badge.Bottom:=Badge.Top+H;
     C.Brush.Color:=BG; C.Pen.Color:=BG;
     C.RoundRect(Badge.Left,Badge.Top,Badge.Right,Badge.Bottom,H,H);
     R:=Badge;
     Fmt:=Fmt or DT_CENTER
   end
 end else begin
   if Key='title_year' then C.Font.Style:=[fsBold];
   if R.Width>Pad*2 then InflateRect(R,-Pad,0);
   if Key='release_year' then Fmt:=Fmt or DT_CENTER
 end;
 C.Brush.Style:=bsClear;
 C.Font.Color:=Ink;
 if R.Right>R.Left then Winapi.Windows.DrawText(C.Handle,PChar(TextValue),-1,R,Fmt);
 C.Brush.Style:=bsSolid;
 C.Brush.Color:=$00F5EFEB;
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
   0: Subtitle.Caption:='Двойной щелчок по фильму открывает карточку';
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
   if ClientWidth>=Px(Self,1210) then Side.Width:=Px(Self,236)
   else if ClientWidth>=Px(Self,1060) then Side.Width:=Px(Self,208)
   else Side.Width:=Px(Self,186);
   if (not Rail.Visible) or (Pages.Width<>View.ClientWidth) then Pages.SetBounds(0,0,View.ClientWidth,View.ClientHeight);
   if Rail.Visible then begin
     TopGap:=TDeskPageAccess(Pages).DisplayRect.Top;
     Pages.SetBounds(0,-TopGap,View.ClientWidth,View.ClientHeight+TopGap)
   end;
 finally Busy:=False end
end;

procedure TDesk.LayoutSearch(Sender:TObject);
var W:Integer;
begin
 if csDestroying in ComponentState then Exit;
 W:=MulDiv(TPanel(Sender).ClientWidth,96,CurrentPPI);
 if W<720 then W:=720;
 Put(FindBox,142,13,W-525,28);
 if SearchBtn<>nil then Put(SearchBtn,W-375,10,74,32);
 if ClearBtn<>nil then Put(ClearBtn,W-294,10,88,32);
 Put(OptionsBtn,W-199,10,94,32);
 if ExportBtn<>nil then Put(ExportBtn,W-98,10,86,32);
 Put(SearchNote,142,55,W-370,22);
 if Quick<>nil then Put(Quick,W-218,48,70,32)
end;

procedure CinemaWorkspace(P:TPageControl; Bar, Tools:TPanel; Grid:TDBGrid;
  Search, FieldBox, Filter, Info, Options, Toggle:TControl);
var D:TDesk; I:Integer; S:string; W:TControl; Buttons:array[0..2] of TButton;
    Stage:string;
    Mark:TPaintBox;
    RailTitle,Details:TPanel; A:TDBText; B:TButton; T:TTabSheet;
 procedure Bound(const Key:string; Y,H,Size:Integer; Strong:Boolean);
 begin
   A:=TDBText.Create(Details); A.Parent:=Details; A.AutoSize:=False;
   Put(A,9,Y,MulDiv(Details.ClientWidth,96,D.CurrentPPI)-18,H); A.Anchors:=[akLeft,akTop,akRight];
   A.Font.Size:=Size; A.Font.Color:=Navy;
   if Strong then A.Font.Style:=[fsBold] else A.Font.Color:=Dim;
   A.WordWrap:=True; A.DataSource:=Grid.DataSource; A.DataField:=Key
 end;
begin
 if (Grid=nil) or (Tools=nil) or (Bar=nil) then Exit;
 if (P=nil) or (Grid.Parent=nil) then
   raise Exception.Create('Cinema Desk — не создана таблица или панель вкладок.');
 D:=TDesk.Create(P.Owner);
 D.Pages:=P;
 for I:=0 to Grid.Parent.ControlCount-1 do begin
   W:=Grid.Parent.Controls[I];
   if (W is TPanel) and (W.Align=alRight) then D.Side:=TPanel(W)
 end;
 if D.Side=nil then begin D.Free; Exit end;
 Stage:='создание боковой панели';
 try
 D.Parent:=P.Parent; D.Caption:=''; D.BevelOuter:=bvNone; D.Align:=alClient;
 D.Rail:=Box(D,alLeft,Navy); D.Rail.Width:=Px(D,174);
 RailTitle:=Box(D.Rail,alTop,Navy); RailTitle.Height:=Px(D,102);
 Mark:=TPaintBox.Create(RailTitle); Mark.Parent:=RailTitle;
 Mark.Align:=alTop; Mark.Height:=Px(D,66); Mark.OnPaint:=D.PaintBrand;
 Txt(RailTitle,'РАБОЧАЯ ОБЛАСТЬ',19,70,149,24,8,$00C6AB95).BringToFront;
 D.RailFooter:=Box(D.Rail,alBottom,Navy);
 D.RailFooter.Height:=Px(D,57);
 D.CompactFooter:=Box(D,alBottom,Mist);
 D.CompactFooter.Height:=Px(D,44);
 D.CompactFooter.Visible:=False;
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
   if S='Фильмы' then S:='Фильмотека';
   D.MenuList.Items.AddObject(S,T)
 end;
 D.Body:=Box(D,alClient,clWhite);
 D.Head:=Box(D.Body,alTop,clWhite);
 D.Head.Height:=Px(D,69);
 D.Title:=Txt(D.Head,'',18,5,390,34,17,Navy);
 D.Subtitle:=Txt(D.Head,'',19,38,560,22,9,Dim);
 D.Subtitle.Font.Style:=[];
 D.View:=Box(D.Body,alClient,Mist);
 Stage:='подключение вкладок';
 P.Align:=alNone; P.Parent:=D.View;
 D.Original:=P.OnChange; P.OnChange:=D.Changed;
 D.MenuList.OnClick:=D.Choose;
 Stage:='выбор активной вкладки';
 D.Changed(P);
 if P.Owner.FindComponent('pnlGenres') is TPanel then begin
   RailTitle:=TPanel(P.Owner.FindComponent('pnlGenres'));
   RailTitle.Width:=Px(P,282);
   Details:=Box(RailTitle,alTop,Mist);
   Details.Height:=Px(P,38);
   Txt(Details,'Справочник жанров',12,0,211,36,11,Navy)
 end;
 if P.Owner.FindComponent('pnlGenreFilms') is TPanel then begin
   Details:=Box(TPanel(P.Owner.FindComponent('pnlGenreFilms')),alTop,Mist);
   Details.Height:=Px(P,38);
   Txt(Details,'Фильмы в выборке',12,0,260,36,11,Navy)
 end;
 Stage:='панель поиска';
 Bar.Color:=Mist;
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
     S:=TButton(W).Caption;
     if S='Найти' then D.SearchBtn:=W;
     if S='Сбросить' then D.ClearBtn:=W;
     if S='Экспорт' then D.ExportBtn:=W
   end
 end;
 Put(FieldBox,12,13,122,28); Put(Filter,14,52,126,24);
 Options.Top:=Px(D,88);
 Bar.OnResize:=D.LayoutSearch; D.LayoutSearch(Bar);
 Stage:='сортировка';
 Tools.Align:=alBottom; Tools.Height:=Px(D,48); Tools.Color:=Mist;
 for I:=0 to 2 do Buttons[I]:=nil;
 for I:=0 to Tools.ControlCount-1 do begin
   W:=Tools.Controls[I];
   if W is TLabel then W.Visible:=False;
   if W is TDBNavigator then Put(W,10,9,138,30);
   if W is TComboBox then Put(W,157,11,173,27);
   if W is TButton then begin
     B:=TButton(W);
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
 Grid.BorderStyle:=bsNone; Grid.Color:=clWhite; Grid.Font.Color:=Navy;
 Grid.Font.Size:=10; Grid.Options:=Grid.Options-[dgColLines,dgRowLines,dgIndicator];
 Grid.DefaultDrawing:=False;
 Grid.OnDrawColumnCell:=D.DrawCell;
 Grid.TitleFont.Style:=[fsBold]; Grid.TitleFont.Color:=Blue;
 Grid.Hint:='Shift + щелчок по заголовку добавляет уровень сортировки';
 Grid.ShowHint:=True;
 for I:=0 to Grid.Columns.Count-1 do begin
   S:=Grid.Columns[I].FieldName;
   if S='title_year' then Grid.Columns[I].Width:=Px(D,256);
   if S='director' then Grid.Columns[I].Width:=Px(D,177);
   if S='genre_text' then Grid.Columns[I].Width:=Px(D,128);
   if S='rating' then Grid.Columns[I].Width:=Px(D,88);
   if S='release_year' then Grid.Columns[I].Width:=Px(D,60);
   if S='duration_text' then Grid.Columns[I].Width:=Px(D,120)
 end;
 // Сортировка использует имена полей, а не позиции столбцов.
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
 TDeskGridAccess(Grid).DefaultRowHeight:=Px(Grid,34);
 Stage:='панель постера';
 D.Side.Color:=clWhite;
 RailTitle:=Box(D.Side,alTop,clWhite); RailTitle.Height:=Px(D,33);
 Txt(RailTitle,'ВЫБРАННЫЙ ФИЛЬМ',8,2,159,24,8,Teal);
 for I:=0 to D.Side.ControlCount-1 do
   if D.Side.Controls[I] is TPaintBox then D.Side.Controls[I].Visible:=False;
 Details:=Box(D.Side,alBottom,clWhite); Details.Height:=Px(D,166);
 Bound('title',5,42,11,True); Bound('director',48,34,9,False);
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
 Stage:='расчёт размеров';
 D.OnResize:=D.Arrange; D.Arrange(nil)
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
 A.Color:=clWhite; Footer.Color:=Mist; Footer.ParentBackground:=False;
 Footer.BevelOuter:=bvNone; Footer.Height:=Px(F,57);
 A.DisableAlign;
 try
   Txt(A,'ОБЛОЖКА',20,9,194,24,9,Teal);
   Put(Find('imgPoster'),20,39,194,283);
   Put(Find('lblMissing'),20,39,194,283);
   B:=Find('btnChoosePoster'); B.Parent:=A; Put(B,20,333,194,32);
   B:=Find('btnRemovePoster'); B.Parent:=A; Put(B,20,371,194,30);
   Row(10,'dbPhoto',20,412,194);
   Row(11,'dbCreatedAt',20,469,139);
   Row(12,'dbId',164,469,50);
   Txt(A,'Основные сведения',244,6,330,32,14,Navy);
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

end.
