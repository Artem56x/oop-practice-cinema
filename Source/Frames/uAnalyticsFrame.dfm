object AnalyticsFrame: TAnalyticsFrame
  Left = 0
  Top = 0
  Width = 960
  Height = 580
  TabOrder = 0
  object pnlBar: TPanel
    Left = 0
    Top = 0
    Width = 960
    Height = 52
    Align = alTop
    BevelOuter = bvNone
    ParentBackground = False
    Color = clWhite
    TabOrder = 0
    object cbGenre: TComboBox
      Left = 12
      Top = 14
      Width = 172
      Height = 23
      Style = csDropDownList
      TabOrder = 0
    end
    object btnRefresh: TButton
      Left = 192
      Top = 9
      Width = 112
      Height = 32
      Caption = 'Обновить'
      TabOrder = 1
    end
    object cbJump: TComboBox
      Left = 315
      Top = 14
      Width = 295
      Height = 23
      Style = csDropDownList
      TabOrder = 2
    end
  end
  object scrollCharts: TScrollBox
    Left = 0
    Top = 52
    Width = 960
    Height = 528
    Align = alClient
    BorderStyle = bsNone
    Color = 16447221
    ParentColor = False
    TabOrder = 1
    VertScrollBar.Tracking = True
    HorzScrollBar.Visible = False
  end
end
