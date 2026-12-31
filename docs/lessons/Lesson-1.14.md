# Урок 1.14. Выборка данных в MS Access

Тема — кинотеатр. В программе готовые запросы выполняются через TADOQuery.Open. Перед сменой текста вызывается Close. Все результаты ниже относятся к исходной выборке из 21 фильма.

## 1. Жанр «Боевик»

WHERE отбирает фильмы по текстовому названию жанра. Число строк — 4.

```sql
SELECT F.[title] AS [Фильм], G.[genre_name] AS [Жанр]
FROM [Films] AS F INNER JOIN [Genres] AS G ON F.[genre_id] = G.[id]
WHERE G.[genre_name] = 'Боевик'
ORDER BY F.[title], F.[id];
```

## 2. Годы 2025–2026

BETWEEN включает обе границы. Число строк — 21.

```sql
SELECT [title] AS [Фильм], [release_year] AS [Год]
FROM [Films]
WHERE [release_year] BETWEEN 2025 AND 2026
ORDER BY [release_year], [title], [id];
```

## 3. Фильмы и жанры

INNER JOIN соединяет фильмы и жанры по идентификатору. Число строк — 21.

```sql
SELECT F.[title] AS [Фильм], F.[director] AS [Режиссёр], G.[genre_name] AS [Жанр]
FROM [Films] AS F INNER JOIN [Genres] AS G ON F.[genre_id] = G.[id]
ORDER BY G.[genre_name], F.[title], F.[id];
```

## 4. По рейтингу ↓

DESC ставит самые высокие оценки первыми. Нулевая оценка участвует в сортировке. Записи с NULL пропускаются. В исходной выборке с пятью нулевыми оценками — 21 строка.

```sql
SELECT [title] AS [Фильм], [rating] AS [Рейтинг]
FROM [Films]
WHERE [rating] IS NOT NULL
ORDER BY [rating] DESC, [title], [id];
```

## 5. По жанрам

LEFT JOIN сохраняет жанры без фильмов. COUNT(F.id) считает только найденные фильмы. Число строк — 9.

```sql
SELECT G.[genre_name] AS [Жанр], COUNT(F.[id]) AS [Фильмов]
FROM [Genres] AS G LEFT JOIN [Films] AS F ON G.[id] = F.[genre_id]
GROUP BY G.[genre_name]
ORDER BY COUNT(F.[id]) DESC, G.[genre_name];
```
