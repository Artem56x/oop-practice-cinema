object frmMain: TfrmMain
  Left = 0
  Top = 0
  Caption = 'Cinema 2.0'
  ClientHeight = 650
  ClientWidth = 984
  Color = clWhite
  Constraints.MinHeight = 480
  Constraints.MinWidth = 760
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poScreenCenter
  OnCreate = FormCreate
  OnDestroy = FormDestroy
  TextHeight = 15
  object sbDatabase: TStatusBar
    Left = 0
    Top = 628
    Width = 984
    Height = 22
    Panels = <>
    SimplePanel = True
    ExplicitTop = 620
    ExplicitWidth = 982
  end
  object pages: TPageControl
    Left = 0
    Top = 0
    Width = 984
    Height = 628
    ActivePage = tabFilms
    Align = alClient
    TabOrder = 0
    ExplicitWidth = 982
    ExplicitHeight = 620
    object tabFilms: TTabSheet
      Caption = #1060#1080#1083#1100#1084#1099
    end
    object tabGenres: TTabSheet
      Caption = #1046#1072#1085#1088#1099
      object splGenres: TSplitter
        Left = 288
        Top = 44
        Width = 6
        Height = 554
        AutoSnap = False
        MinSize = 276
        ResizeStyle = rsUpdate
      end
      object pnlFilter: TPanel
        Left = 0
        Top = 0
        Width = 976
        Height = 44
        Align = alTop
        BevelOuter = bvNone
        TabOrder = 0
        object lblFilmCount: TLabel
          Left = 306
          Top = 14
          Width = 9
          Height = 15
          Caption = '...'
        end
        object chkAllFilms: TCheckBox
          Left = 12
          Top = 12
          Width = 200
          Height = 20
          Caption = #1042#1089#1077' '#1092#1080#1083#1100#1084#1099
          TabOrder = 0
          OnClick = chkAllFilmsClick
        end
      end
      object pnlGenres: TPanel
        Left = 0
        Top = 44
        Width = 288
        Height = 554
        Align = alLeft
        BevelOuter = bvNone
        Constraints.MinWidth = 276
        TabOrder = 1
      end
      object pnlGenreFilms: TPanel
        Left = 294
        Top = 44
        Width = 682
        Height = 554
        Align = alClient
        BevelOuter = bvNone
        Constraints.MinWidth = 330
        TabOrder = 2
      end
    end
    object tabPractice: TTabSheet
      Caption = #1055#1088#1072#1082#1090#1080#1082#1072' '#1054#1054#1055' '#183' '#1074' '#1087#1072#1084#1103#1090#1080
      object lblTitle: TLabel
        Left = 30
        Top = 30
        Width = 99
        Height = 15
        Caption = #1053#1072#1079#1074#1072#1085#1080#1077' '#1092#1080#1083#1100#1084#1072
      end
      object lblDirector: TLabel
        Left = 350
        Top = 30
        Width = 54
        Height = 15
        Caption = #1056#1077#1078#1080#1089#1089#1105#1088
      end
      object lblReleaseYear: TLabel
        Left = 670
        Top = 30
        Width = 68
        Height = 15
        Caption = #1043#1086#1076' '#1074#1099#1087#1091#1089#1082#1072
      end
      object lblDuration: TLabel
        Left = 30
        Top = 110
        Width = 111
        Height = 15
        Caption = #1044#1083#1080#1090#1077#1083#1100#1085#1086#1089#1090#1100' ('#1084#1080#1085')'
      end
      object lblRating: TLabel
        Left = 350
        Top = 110
        Width = 44
        Height = 15
        Caption = #1056#1077#1081#1090#1080#1085#1075
      end
      object lblFilms: TLabel
        Left = 30
        Top = 265
        Width = 95
        Height = 15
        Caption = #1057#1087#1080#1089#1086#1082' '#1092#1080#1083#1100#1084#1086#1074
      end
      object edtTitle: TEdit
        Left = 30
        Top = 55
        Width = 290
        Height = 23
        TabOrder = 0
        TextHint = #1042#1074#1077#1076#1080#1090#1077' '#1085#1072#1079#1074#1072#1085#1080#1077' '#1092#1080#1083#1100#1084#1072
      end
      object edtDirector: TEdit
        Left = 350
        Top = 55
        Width = 290
        Height = 23
        TabOrder = 1
        TextHint = #1042#1074#1077#1076#1080#1090#1077' '#1080#1084#1103' '#1088#1077#1078#1080#1089#1089#1105#1088#1072
      end
      object edtReleaseYear: TEdit
        Left = 670
        Top = 55
        Width = 280
        Height = 23
        TabOrder = 2
        TextHint = #1053#1072#1087#1088#1080#1084#1077#1088', 2014'
      end
      object edtDuration: TEdit
        Left = 30
        Top = 135
        Width = 290
        Height = 23
        TabOrder = 3
        TextHint = #1053#1072#1087#1088#1080#1084#1077#1088', 169'
      end
      object edtRating: TEdit
        Left = 350
        Top = 135
        Width = 290
        Height = 23
        TabOrder = 4
        TextHint = #1054#1090' 0 '#1076#1086' 10'
      end
      object btnAddFilm: TButton
        Left = 30
        Top = 195
        Width = 200
        Height = 40
        Caption = #1044#1086#1073#1072#1074#1080#1090#1100' '#1092#1080#1083#1100#1084
        TabOrder = 5
        OnClick = btnAddFilmClick
      end
      object btnLoadExamples: TButton
        Left = 245
        Top = 195
        Width = 200
        Height = 40
        Caption = #1047#1072#1075#1088#1091#1079#1080#1090#1100' 3 '#1092#1080#1083#1100#1084#1072
        TabOrder = 6
        OnClick = btnLoadExamplesClick
      end
      object btnClear: TButton
        Left = 480
        Top = 195
        Width = 200
        Height = 40
        Caption = #1054#1095#1080#1089#1090#1080#1090#1100' '#1089#1087#1080#1089#1086#1082
        TabOrder = 7
        OnClick = btnClearClick
      end
      object btnAddGenre: TButton
        Left = 705
        Top = 195
        Width = 245
        Height = 40
        Caption = #1044#1086#1073#1072#1074#1080#1090#1100' '#1078#1072#1085#1088
        TabOrder = 8
        OnClick = btnAddGenreClick
      end
      object memFilms: TMemo
        Left = 30
        Top = 295
        Width = 920
        Height = 280
        ReadOnly = True
        ScrollBars = ssBoth
        TabOrder = 9
        WordWrap = False
      end
    end
  end
end
