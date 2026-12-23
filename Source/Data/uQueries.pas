unit uQueries;

interface

uses Data.Win.ADODB;

const
  AnalyticsFilms = 'SELECT F.[release_year], F.[duration_min], F.[rating], F.[director], F.[country], F.[age_category] FROM [Films] AS F';
  AnalyticsGenres = 'SELECT G.[genre_name] AS [genre_label], Count(F.[id]) AS [film_total], Avg(F.[rating]) AS [mean_score] FROM [Genres] AS G LEFT JOIN [Films] AS F ON G.[id] = F.[genre_id]';
  AnalyticsGroupBy = ' GROUP BY G.[id], G.[genre_name] ORDER BY Count(F.[id]) DESC, G.[genre_name]';

  ReportNames: array[1..12] of string = (
    '1. Каталог с жанрами',
    '2. Фильмы выбранного жанра',
    '3. Рейтинг от заданного значения',
    '4. Фильмы по годам',
    '5. Десять лучших фильмов',
    '6. Количество фильмов по жанрам',
    '7. Средний рейтинг по жанрам',
    '8. Средняя длительность',
    '9. Без имени файла постера',
    '10. Без оценки',
    '11. Количество фильмов по режиссёрам',
    '12. Самые короткие и длинные');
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
    class function PrepareReport(Q: TADOQuery; Number: Integer;
      const Genre, Score, YearA, YearB: string): string; static;
    class function QueryText(Index: Integer): string; static;
    class function ButtonText(Index: Integer): string; static;
  end;

implementation

uses System.SysUtils, Data.DB, System.DateUtils;

class function TQueryManager.PrepareReport(Q: TADOQuery; Number: Integer;
  const Genre, Score, YearA, YearB: string): string;
var
  S, N: string;
  LowYear, HighYear: Integer;
  MinScore: Double;
  FS: TFormatSettings;
begin
  case Number of
    1: S := 'SELECT F.[title] AS [Фильм], F.[director] AS [Режиссёр], G.[genre_name] AS [Жанр]' + sLineBreak +
      'FROM [Films] AS F INNER JOIN [Genres] AS G ON F.[genre_id] = G.[id]' + sLineBreak +
      'ORDER BY F.[title], F.[id]';
    2: S := 'SELECT F.[title] AS [Фильм], G.[genre_name] AS [Жанр]' + sLineBreak +
      'FROM [Films] AS F INNER JOIN [Genres] AS G ON F.[genre_id] = G.[id]' + sLineBreak +
      'WHERE G.[genre_name] = :pGenreName' + sLineBreak +
      'ORDER BY F.[title], F.[id]';
    3: S := 'SELECT [title] AS [Фильм], [rating] AS [Рейтинг]' + sLineBreak +
      'FROM [Films] WHERE [rating] >= :pMin' + sLineBreak +
      'ORDER BY [rating] DESC, [title], [id]';
    4: S := 'SELECT [title] AS [Фильм], [release_year] AS [Год]' + sLineBreak +
      'FROM [Films] WHERE [release_year] BETWEEN :pFrom AND :pTo' + sLineBreak +
      'ORDER BY [release_year], [title], [id]';
    5: S := 'SELECT TOP 10 [title] AS [Фильм], [rating] AS [Рейтинг]' + sLineBreak +
      'FROM [Films] WHERE [rating] IS NOT NULL' + sLineBreak +
      'ORDER BY [rating] DESC, [title], [id]';
    6: S := 'SELECT G.[genre_name] AS [Жанр], COUNT(F.[id]) AS [Фильмов]' + sLineBreak +
      'FROM [Genres] AS G LEFT JOIN [Films] AS F ON G.[id] = F.[genre_id]' + sLineBreak +
      'GROUP BY G.[genre_name]' + sLineBreak +
      'ORDER BY COUNT(F.[id]) DESC, G.[genre_name]';
    7: S := 'SELECT G.[genre_name] AS [Жанр], COUNT(F.[rating]) AS [Оценок], AVG(F.[rating]) AS [Средний рейтинг]' + sLineBreak +
      'FROM [Genres] AS G LEFT JOIN [Films] AS F ON G.[id] = F.[genre_id]' + sLineBreak +
      'GROUP BY G.[genre_name]' + sLineBreak +
      'ORDER BY AVG(F.[rating]) DESC, G.[genre_name]';
    8: S := 'SELECT AVG([duration_min]) AS [Среднее минут] FROM [Films]';
    9: S := 'SELECT [title] AS [Фильм], [release_year] AS [Год]' + sLineBreak +
      'FROM [Films] WHERE [photo] IS NULL OR Len(Trim([photo])) = 0' + sLineBreak +
      'ORDER BY [title], [id]';
    10: S := 'SELECT [title] AS [Фильм], [release_year] AS [Год]' + sLineBreak +
      'FROM [Films] WHERE [rating] IS NULL' + sLineBreak +
      'ORDER BY [title], [id]';
    11: S := 'SELECT [director] AS [Режиссёр], COUNT([id]) AS [Фильмов]' + sLineBreak +
      'FROM [Films] GROUP BY [director]' + sLineBreak +
      'ORDER BY COUNT([id]) DESC, [director]';
    12: S := 'SELECT F.[title] AS [Фильм], F.[duration_min] AS [Минуты]' + sLineBreak +
      'FROM [Films] AS F' + sLineBreak +
      'WHERE F.[duration_min] = (SELECT MIN(A.[duration_min]) FROM [Films] AS A)' + sLineBreak +
      'OR F.[duration_min] = (SELECT MAX(B.[duration_min]) FROM [Films] AS B)' + sLineBreak +
      'ORDER BY F.[duration_min], F.[title], F.[id]';
  else
    raise EArgumentException.Create('Выбери запрос.');
  end;
  Q.Close;
  Q.ParamCheck := True;
  Q.SQL.Text := S;
  // Для выполнения используются параметры. В редактор выводится отдельная копия.
  Result := S;
  case Number of
    2:
      begin
        if Trim(Genre) = '' then raise Exception.Create('Выбери жанр.');
        with Q.Parameters.ParamByName('pGenreName') do
        begin
          DataType := ftWideString;
          Size := 60;
          Value := Genre;
        end;
        Result := StringReplace(S, ':pGenreName', QuotedStr(Genre), []);
      end;
    3:
      begin
        FS := TFormatSettings.Create;
        FS.DecimalSeparator := '.';
        FS.ThousandSeparator := #0;
        N := StringReplace(Trim(Score), ',', '.', [rfReplaceAll]);
        if not TryStrToFloat(N, MinScore, FS) then
          raise Exception.Create('Введи рейтинг числом, например 7,5.');
        if not ((MinScore >= 0) and (MinScore <= 10)) then
          raise Exception.Create('Рейтинг должен быть от 0 до 10.');
        // Учитываем погрешность исходных значений Single.
        if MinScore > 0 then MinScore := MinScore - 0.000001;
        Q.Parameters.ParamByName('pMin').Value := MinScore;
        Result := StringReplace(S, ':pMin', FloatToStr(MinScore, FS), []);
      end;
    4:
      begin
        if not TryStrToInt(Trim(YearA), LowYear) then raise Exception.Create('Проверь начальный год.');
        if not TryStrToInt(Trim(YearB), HighYear) then raise Exception.Create('Проверь конечный год.');
        if (LowYear < 1888) or (HighYear > YearOf(Date) + 1) or (LowYear > HighYear) then
          raise Exception.Create('Проверь диапазон лет и порядок границ.');
        Q.Parameters.ParamByName('pFrom').Value := LowYear;
        Q.Parameters.ParamByName('pTo').Value := HighYear;
        Result := StringReplace(S, ':pFrom', IntToStr(LowYear), []);
        Result := StringReplace(Result, ':pTo', IntToStr(HighYear), []);
      end;
  end;
end;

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
      'WHERE [rating] IS NOT NULL' + sLineBreak +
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
