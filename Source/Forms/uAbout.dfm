object frmAbout: TfrmAbout
  Left = 0
  Top = 0
  BorderIcons = [biSystemMenu]
  BorderStyle = bsDialog
  Caption = #1054#32#1087#1088#1086#1075#1088#1072#1084#1084#1077
  ClientHeight = 318
  ClientWidth = 460
  Color = clWhite
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -14
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poOwnerFormCenter
  Scaled = True
  PixelsPerInch = 96
  DesignSize = (
    460
    318)
  TextHeight = 19
  object imgLogo: TImage
    Left = 26
    Top = 24
    Width = 78
    Height = 78
    Center = True
    Proportional = True
    Stretch = True
  end
  object lblTitle: TLabel
    Left = 125
    Top = 28
    Caption = 'Cinema 2.0'
    Font.Charset = DEFAULT_CHARSET
    Font.Color = 2367776
    Font.Height = -28
    Font.Name = 'Segoe UI'
    Font.Style = [fsBold]
    ParentFont = False
  end
  object lblSubtitle: TLabel
    Left = 126
    Top = 68
    Caption = #1050#1072#1090#1072#1083#1086#1075#32#1092#1080#1083#1100#1084#1086#1074
    Font.Charset = DEFAULT_CHARSET
    Font.Color = 8155240
    Font.Height = -16
    Font.Name = 'Segoe UI'
    Font.Style = []
    ParentFont = False
  end
  object lblVersion: TLabel
    Left = 26
    Top = 124
    Caption = #1042#1077#1088#1089#1080#1103
    Font.Charset = DEFAULT_CHARSET
    Font.Color = 13128758
    Font.Height = -15
    Font.Name = 'Segoe UI'
    Font.Style = [fsBold]
    ParentFont = False
  end
  object lblAuthor: TLabel
    Left = 26
    Top = 157
    Caption = #1044#1091#1076#1085#1080#1082#32#1040#1088#1090#1105#1084#32#1057#1077#1088#1075#1077#1077#1074#1080#1095
    Font.Charset = DEFAULT_CHARSET
    Font.Color = 2367776
    Font.Height = -17
    Font.Name = 'Segoe UI'
    Font.Style = [fsBold]
    ParentFont = False
  end
  object lblGroup: TLabel
    Left = 26
    Top = 187
    Caption = #1042#1058#1043#1050#32#32#183#32#32#50#52#45#1048#1057#45#49#32#32#183#32#32#50#48#50#54
    Font.Charset = DEFAULT_CHARSET
    Font.Color = 8155240
    Font.Height = -15
    Font.Name = 'Segoe UI'
    Font.Style = []
    ParentFont = False
  end
  object lblPlatform: TLabel
    Left = 26
    Top = 218
    Caption = #68#101#108#112#104#105#32#49#50#32#32#183#32#32#86#67#76#32#32#183#32#32#65#68#79#32#32#183#32#32#77#105#99#114#111#115#111#102#116#32#65#99#99#101#115#115
    Font.Charset = DEFAULT_CHARSET
    Font.Color = 8155240
    Font.Height = -15
    Font.Name = 'Segoe UI'
    Font.Style = []
    ParentFont = False
  end
  object btnClose: TButton
    Left = 318
    Top = 260
    Width = 116
    Height = 36
    Anchors = [akRight, akBottom]
    Cancel = True
    Caption = #1047#1072#1082#1088#1099#1090#1100
    Default = True
    ModalResult = 1
    TabOrder = 0
  end
end
