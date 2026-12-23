unit uQueries;

interface

const
  StudyCondition = ' WHERE [genre_id]=:pGenre AND [is_favorite]=False';
  StudyPreview = 'SELECT [id], [title] FROM [Films]' + StudyCondition + ' ORDER BY [id]';
  StudyCommands: array[0..3] of string = (
    'INSERT INTO [Films] ([title],[director],[release_year],[duration_min],[genre_id],[created_at],[is_favorite]) VALUES (:pTitle,:pDirector,:pYear,:pMinutes,:pGenre,Now(),False)',
    'UPDATE [Films] SET [title]=:pTitle,[director]=:pDirector,[release_year]=:pYear,[duration_min]=:pMinutes,[genre_id]=:pGenre WHERE [id]=:pID',
    'DELETE FROM [Films] WHERE [id]=:pID',
    'UPDATE [Films] SET [is_favorite]=True' + StudyCondition);

type
  TQueryManager = class
  public
    class function QueryText(Index: Integer): string; static;
    class function ButtonText(Index: Integer): string; static;
  end;

implementation

uses System.SysUtils;

class function TQueryManager.QueryText(Index: Integer): string;
begin
  case Index of
    0: Result := 'SELECT F.[title] AS [Фильм], G.[genre_name] AS [Жанр]' + sLineBreak +
      'FROM [Films] AS F INNER JOIN [Genres] AS G ON F.[genre_id] = G.[id]' + sLineBreak +
      'WHERE G.[genre_name] = ''Боевик''' + sLineBreak +
      'ORDER BY F.[title], F.[id]';
    1: Result := 'SELECT [title] AS [Фильм], [release_year] AS [Год]' + sLineBreak +
      'FROM [Films]' + sLineBreak +
      'WHERE [release_year] BETWEEN 2025 AND 2026' + sLineBreak +
      'ORDER BY [release_year], [title], [id]';
    2: Result := 'SELECT F.[title] AS [Фильм], F.[director] AS [Режиссёр], G.[genre_name] AS [Жанр]' + sLineBreak +
      'FROM [Films] AS F INNER JOIN [Genres] AS G ON F.[genre_id] = G.[id]' + sLineBreak +
      'ORDER BY G.[genre_name], F.[title], F.[id]';
    3: Result := 'SELECT [title] AS [Фильм], [rating] AS [Рейтинг]' + sLineBreak +
      'FROM [Films]' + sLineBreak +
      'WHERE [rating] > 0' + sLineBreak +
      'ORDER BY [rating] DESC, [title], [id]';
    4: Result := 'SELECT G.[genre_name] AS [Жанр], COUNT(F.[id]) AS [Фильмов]' + sLineBreak +
      'FROM [Genres] AS G LEFT JOIN [Films] AS F ON G.[id] = F.[genre_id]' + sLineBreak +
      'GROUP BY G.[genre_name]' + sLineBreak +
      'ORDER BY COUNT(F.[id]) DESC, G.[genre_name]';
  else
    raise EArgumentException.Create('Неизвестный номер запроса');
  end;
end;

class function TQueryManager.ButtonText(Index: Integer): string;
begin
  case Index of
    0: Result := 'Жанр «Боевик»';
    1: Result := 'Годы 2025–2026';
    2: Result := 'Фильмы и жанры';
    3: Result := 'По рейтингу ↓';
    4: Result := 'По жанрам';
  else
    raise EArgumentException.Create('Неизвестный номер запроса');
  end;
end;

end.
