object frmFilmCard: TfrmFilmCard
  BorderStyle = bsDialog
  ClientHeight = 600
  ClientWidth = 812
  Color = clWhite
  Font.Charset = DEFAULT_CHARSET
  Font.Height = -14
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poMainFormCenter
  PixelsPerInch = 96
  object qryGenreList: TADOQuery
    LockType = ltReadOnly
    Parameters = <>
    Left = 64
    Top = 80
  end
  object dsGenreList: TDataSource
    AutoEdit = False
    DataSet = qryGenreList
    Left = 160
    Top = 80
  end
  object tblCard: TADOTable
    LockType = ltOptimistic
    TableName = 'Films'
    BeforePost = tblCardBeforePost
    Left = 64
    Top = 160
  end
  object dsCard: TDataSource
    AutoEdit = False
    DataSet = tblCard
    Left = 160
    Top = 160
  end
  object scrollFields: TScrollBox
    Left = 0
    Top = 0
    Width = 812
    Height = 540
    Align = alClient
    BorderStyle = bsNone
    AutoScroll = True
    TabOrder = 0
    object imgPoster: TImage
      Left = 22
      Top = 22
      Width = 218
      Height = 324
      Center = True
      Proportional = True
      Stretch = True
    end
    object lblMissing: TLabel
      Left = 24
      Top = 168
      Width = 214
      Height = 22
      Caption = #1055#1086#1089#1090#1077#1088#32#1085#1077#1076#1086#1089#1090#1091#1087#1077#1085
      AutoSize = False
      Alignment = taCenter
    end
    object lblField0: TLabel
      Left = 264
      Top = 16
      Width = 524
      Height = 19
      Caption = #1053#1072#1079#1074#1072#1085#1080#1077#32#1092#1080#1083#1100#1084#1072
      Font.Color = clGrayText
      ParentFont = False
    end
    object dbTitle: TDBEdit
      Left = 264
      Top = 37
      Width = 524
      Height = 26
      DataSource = dsCard
      DataField = 'title'
      TabOrder = 0
    end
    object lblField1: TLabel
      Left = 264
      Top = 76
      Width = 524
      Height = 19
      Caption = #1056#1077#1078#1080#1089#1089#1105#1088
      Font.Color = clGrayText
      ParentFont = False
    end
    object dbDirector: TDBEdit
      Left = 264
      Top = 97
      Width = 524
      Height = 26
      DataSource = dsCard
      DataField = 'director'
      TabOrder = 1
    end
    object lblField2: TLabel
      Left = 264
      Top = 136
      Width = 252
      Height = 19
      Caption = #1046#1072#1085#1088
      Font.Color = clGrayText
      ParentFont = False
    end
    object dbGenreId: TDBLookupComboBox
      Left = 264
      Top = 157
      Width = 252
      Height = 26
      DataSource = dsCard
      DataField = 'genre_id'
      TabOrder = 2
      ListSource = dsGenreList
      KeyField = 'id'
      ListField = 'genre_name'
    end
    object lblField3: TLabel
      Left = 532
      Top = 136
      Width = 112
      Height = 19
      Caption = #1060#1086#1088#1084#1072#1090
      Font.Color = clGrayText
      ParentFont = False
    end
    object dbFilmFormat: TDBComboBox
      Left = 532
      Top = 157
      Width = 112
      Height = 26
      DataSource = dsCard
      DataField = 'film_format'
      TabOrder = 3
      Style = csDropDownList
      Items.Strings = (
        '2D'
        '3D')
    end
    object lblField4: TLabel
      Left = 660
      Top = 136
      Width = 128
      Height = 19
      Caption = #1042#1086#1079#1088#1072#1089#1090
      Font.Color = clGrayText
      ParentFont = False
    end
    object dbAgeCategory: TDBEdit
      Left = 660
      Top = 157
      Width = 128
      Height = 26
      DataSource = dsCard
      DataField = 'age_category'
      TabOrder = 4
    end
    object lblField5: TLabel
      Left = 264
      Top = 196
      Width = 148
      Height = 19
      Caption = #1043#1086#1076#32#1074#1099#1087#1091#1089#1082#1072
      Font.Color = clGrayText
      ParentFont = False
    end
    object dbReleaseYear: TDBEdit
      Left = 264
      Top = 217
      Width = 148
      Height = 26
      DataSource = dsCard
      DataField = 'release_year'
      TabOrder = 5
    end
    object lblField6: TLabel
      Left = 428
      Top = 196
      Width = 146
      Height = 19
      Caption = #1052#1080#1085#1091#1090#1099
      Font.Color = clGrayText
      ParentFont = False
    end
    object dbDurationMin: TDBEdit
      Left = 428
      Top = 217
      Width = 146
      Height = 26
      DataSource = dsCard
      DataField = 'duration_min'
      TabOrder = 6
    end
    object lblField7: TLabel
      Left = 590
      Top = 196
      Width = 198
      Height = 19
      Caption = #1056#1077#1081#1090#1080#1085#1075#32#40#48#8211#49#48#41
      Font.Color = clGrayText
      ParentFont = False
    end
    object dbRating: TDBEdit
      Left = 590
      Top = 217
      Width = 198
      Height = 26
      DataSource = dsCard
      DataField = 'rating'
      TabOrder = 7
    end
    object lblField8: TLabel
      Left = 264
      Top = 256
      Width = 524
      Height = 19
      Caption = #1057#1090#1088#1072#1085#1072
      Font.Color = clGrayText
      ParentFont = False
    end
    object dbCountry: TDBEdit
      Left = 264
      Top = 277
      Width = 524
      Height = 26
      DataSource = dsCard
      DataField = 'country'
      TabOrder = 8
    end
    object lblField9: TLabel
      Left = 264
      Top = 316
      Width = 524
      Height = 19
      Caption = #1054#1087#1080#1089#1072#1085#1080#1077
      Font.Color = clGrayText
      ParentFont = False
    end
    object dbFilmDescription: TDBMemo
      Left = 264
      Top = 337
      Width = 524
      Height = 129
      DataSource = dsCard
      DataField = 'film_description'
      TabOrder = 9
      ScrollBars = ssVertical
    end
    object lblField10: TLabel
      Left = 22
      Top = 358
      Width = 218
      Height = 19
      Caption = #1060#1072#1081#1083#32#1087#1086#1089#1090#1077#1088#1072
      Font.Color = clGrayText
      ParentFont = False
    end
    object dbPhoto: TDBEdit
      Left = 22
      Top = 379
      Width = 218
      Height = 26
      DataSource = dsCard
      DataField = 'photo'
      TabOrder = 10
      ReadOnly = True
      TabStop = False
      Color = clBtnFace
    end
    object lblField11: TLabel
      Left = 22
      Top = 418
      Width = 218
      Height = 19
      Caption = #1044#1086#1073#1072#1074#1083#1077#1085
      Font.Color = clGrayText
      ParentFont = False
    end
    object dbCreatedAt: TDBEdit
      Left = 22
      Top = 439
      Width = 218
      Height = 26
      DataSource = dsCard
      DataField = 'created_at'
      TabOrder = 11
      ReadOnly = True
      TabStop = False
      Color = clBtnFace
    end
    object lblField12: TLabel
      Left = 22
      Top = 478
      Width = 85
      Height = 19
      Caption = #1050#1086#1076
      Font.Color = clGrayText
      ParentFont = False
    end
    object dbId: TDBEdit
      Left = 22
      Top = 499
      Width = 85
      Height = 26
      DataSource = dsCard
      DataField = 'id'
      TabOrder = 12
      ReadOnly = True
      TabStop = False
      Color = clBtnFace
    end
    object dbIsFavorite: TDBCheckBox
      Left = 264
      Top = 492
      Width = 180
      Height = 26
      Caption = #1048#1079#1073#1088#1072#1085#1085#1086#1077
      DataSource = dsCard
      DataField = 'is_favorite'
      TabOrder = 13
    end
  end
  object pnlActions: TPanel
    Left = 0
    Top = 540
    Width = 812
    Height = 60
    Align = alBottom
    BevelOuter = bvNone
    TabOrder = 1
    object btnChoosePoster: TButton
      Left = 18
      Top = 10
      Width = 166
      Height = 39
      Caption = 'Выбрать постер…'
      TabOrder = 2
      OnClick = btnChoosePosterClick
    end
    object btnRemovePoster: TButton
      Left = 192
      Top = 10
      Width = 146
      Height = 39
      Caption = 'Убрать постер'
      TabOrder = 3
      OnClick = btnRemovePosterClick
    end
    object btnCancel: TButton
      Left = 524
      Top = 10
      Width = 122
      Height = 39
      Anchors = [akTop, akRight]
      Caption = #1054#1090#1084#1077#1085#1072
      Cancel = True
      TabOrder = 0
      OnClick = btnCancelClick
    end
    object btnSave: TButton
      Left = 658
      Top = 10
      Width = 130
      Height = 39
      Anchors = [akTop, akRight]
      Caption = #1057#1086#1093#1088#1072#1085#1080#1090#1100
      Default = True
      TabOrder = 1
      OnClick = btnSaveClick
    end
  end
end
