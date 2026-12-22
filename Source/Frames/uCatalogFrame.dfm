object CatalogFrame: TCatalogFrame
  Left = 0
  Top = 0
  Width = 960
  Height = 540
  TabOrder = 0
  object pnlTools: TPanel
    Left = 0
    Top = 0
    Width = 960
    Height = 52
    Align = alTop
    BevelOuter = bvNone
    Color = clWhite
    ParentBackground = False
    TabOrder = 0
    object lblMode: TLabel
      Left = 204
      Top = 18
      Caption = #1058#1086#1083#1100#1082#1086#32#1087#1088#1086#1089#1084#1086#1090#1088
    end
    object navRows: TDBNavigator
      Left = 12
      Top = 10
      Width = 176
      Height = 32
      VisibleButtons = [nbFirst, nbPrior, nbNext, nbLast]
      Hints.Strings = (
      #1055#1077#1088#1074#1072#1103#32#1079#1072#1087#1080#1089#1100
      #1055#1088#1077#1076#1099#1076#1091#1097#1072#1103#32#1079#1072#1087#1080#1089#1100
      #1057#1083#1077#1076#1091#1102#1097#1072#1103#32#1079#1072#1087#1080#1089#1100
      #1055#1086#1089#1083#1077#1076#1085#1103#1103#32#1079#1072#1087#1080#1089#1100
      #1044#1086#1073#1072#1074#1080#1090#1100#32#1079#1072#1087#1080#1089#1100
      #1059#1076#1072#1083#1080#1090#1100#32#1079#1072#1087#1080#1089#1100
      #1056#1077#1076#1072#1082#1090#1080#1088#1086#1074#1072#1090#1100#32#1079#1072#1087#1080#1089#1100
      #1057#1086#1093#1088#1072#1085#1080#1090#1100#32#1080#1079#1084#1077#1085#1077#1085#1080#1103
      #1054#1090#1084#1077#1085#1080#1090#1100#32#1080#1079#1084#1077#1085#1077#1085#1080#1103
      #1054#1073#1085#1086#1074#1080#1090#1100#32#1076#1072#1085#1085#1099#1077)
      ParentShowHint = False
      ShowHint = True
      TabOrder = 0
    end
  end
  object gridRows: TDBGrid
    Left = 0
    Top = 52
    Width = 960
    Height = 488
    Align = alClient
    Options = [dgTitles, dgIndicator, dgColumnResize, dgColLines, dgRowLines, dgTabs, dgRowSelect, dgAlwaysShowSelection, dgTitleClick]
    ReadOnly = True
    TabOrder = 1
  end
end
