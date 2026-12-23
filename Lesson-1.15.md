# 1.15. Параметризованные запросы в Cinema

Быстрый поиск в uData.pas использует LIKE :needle. Значение передаётся через Parameters.ParamByName. Изменения этого урока выполняются в отдельной копии study.accdb.

В окне SQL редактируются пять полей. Смена строки загружает её значения в поля ввода. Для добавления вводятся новые данные, для изменения и удаления используется ID выбранной строки. Повторное добавление с теми же названием, режиссёром и годом отклоняется.

## Добавление

~~~sql
INSERT INTO [Films] ([title],[director],[release_year],[duration_min],[genre_id],[created_at],[is_favorite])
VALUES (:pTitle,:pDirector,:pYear,:pMinutes,:pGenre,Now(),False);
~~~

## Правка по ID

~~~sql
UPDATE [Films] SET [title]=:pTitle,[director]=:pDirector,[release_year]=:pYear,[duration_min]=:pMinutes,[genre_id]=:pGenre
WHERE [id]=:pID;
~~~

## Удаление по ID

~~~sql
DELETE FROM [Films]
WHERE [id]=:pID;
~~~

## Просмотр группы

~~~sql
SELECT [id], [title] FROM [Films]
WHERE [genre_id]=:pGenre AND [is_favorite]=False ORDER BY [id];
~~~

## Добавление в избранное

~~~sql
UPDATE [Films] SET [is_favorite]=True
WHERE [genre_id]=:pGenre AND [is_favorite]=False;
~~~

SELECT выполняется через Open. Для изменения данных используется ExecSQL. Полученное число строк сверяется с ожидаемым до CommitTrans. При несовпадении выполняется RollbackTrans. После сохранения вызывается Films.Requery.
