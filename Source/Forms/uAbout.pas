unit uAbout;

interface

uses
  System.Classes, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, Vcl.ExtCtrls;

const
  CinemaTitle = 'Cinema 2.0';
  CinemaVersion = '1.0.0';

type
  TfrmAbout = class(TForm)
    imgLogo: TImage;
    lblTitle: TLabel;
    lblSubtitle: TLabel;
    lblVersion: TLabel;
    lblAuthor: TLabel;
    lblGroup: TLabel;
    lblPlatform: TLabel;
    btnClose: TButton;
  private
    procedure PrepareBrand;
  public
    class procedure OpenDialog(Host: TForm); static;
  end;

procedure ShowCinemaSplash;
procedure HideCinemaSplash;

implementation

uses System.SysUtils, Winapi.Windows, Vcl.Graphics;

{$R *.dfm}

var
  Splash: TfrmAbout;

// Размеры в DFM заданы при 96 DPI. Масштабированием управляет VCL.
procedure TfrmAbout.PrepareBrand;
var
  Ico: TIcon;
  H: HICON;
begin
  Color := $001D1815;
  lblTitle.Font.Color := clWhite;
  lblSubtitle.Font.Color := $00CCE592;
  lblAuthor.Font.Color := clWhite;
  lblGroup.Font.Color := $00D3CEC9;
  lblPlatform.Font.Color := $00D3CEC9;
  lblVersion.Font.Color := $00CCE592;
  lblTitle.Caption := CinemaTitle;
  lblVersion.Caption := 'Версия ' + CinemaVersion;
  Ico := TIcon.Create;
  try
    H := HICON(LoadImage(HInstance, 'MAINICON', IMAGE_ICON,
      imgLogo.Width, imgLogo.Height, 0));
    if H <> 0 then Ico.Handle := H
    else Ico.Assign(Application.Icon);
    imgLogo.Picture.Assign(Ico);
  finally
    Ico.Free;
  end;
end;

class procedure TfrmAbout.OpenDialog(Host: TForm);
var
  D: TfrmAbout;
begin
  D := TfrmAbout.Create(Host);
  try
    D.PrepareBrand;
    D.ShowModal;
  finally
    D.Free;
  end;
end;

procedure ShowCinemaSplash;
begin
  Splash := TfrmAbout.Create(nil);
  Splash.BorderStyle := bsNone;
  Splash.Position := poScreenCenter;
  Splash.PrepareBrand;
  Splash.btnClose.Visible := False;
  Splash.lblAuthor.Visible := False;
  Splash.lblGroup.Visible := False;
  Splash.lblPlatform.Visible := False;
  Splash.lblVersion.Caption := 'Загрузка каталога…';
  Splash.ClientHeight := Splash.lblVersion.Top + Splash.lblVersion.Height +
    Splash.imgLogo.Top;
  Splash.Show;
  Splash.Update;
end;

procedure HideCinemaSplash;
begin
  FreeAndNil(Splash);
end;

end.
