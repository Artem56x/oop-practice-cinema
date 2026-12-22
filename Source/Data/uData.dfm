object dmCinema: TdmCinema
  Height = 328
  Width = 440
  object conCinema: TADOConnection
    LoginPrompt = False
    Left = 56
    Top = 40
  end
  object tblFilms: TADOTable
    Connection = conCinema
    LockType = ltReadOnly
    TableName = 'Films'
    Left = 184
    Top = 40
  end
  object dsFilms: TDataSource
    AutoEdit = False
    DataSet = tblFilms
    Left = 320
    Top = 40
  end
  object tblGenres: TADOTable
    Connection = conCinema
    LockType = ltReadOnly
    TableName = 'Genres'
    Left = 184
    Top = 136
  end
  object dsGenres: TDataSource
    AutoEdit = False
    DataSet = tblGenres
    Left = 320
    Top = 136
  end
  object tblGenreFilms: TADOTable
    Connection = conCinema
    LockType = ltReadOnly
    TableName = 'Films'
    Left = 184
    Top = 232
  end
  object dsGenreFilms: TDataSource
    AutoEdit = False
    DataSet = tblGenreFilms
    Left = 320
    Top = 232
  end
end
