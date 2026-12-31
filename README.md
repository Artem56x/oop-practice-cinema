# Cinema 2.0 · Glass & Desk Edition

**Каталог фильмов для Windows с двумя интерфейсами и общей базой данных.** В Glass можно выбрать фильм по постеру и посмотреть трейлер. В Desk удобно сравнивать записи, исправлять данные и готовить отчёты.

[Релиз v1.0.0](https://github.com/Artem56x/oop-practice-cinema/releases/tag/v1.0.0) · [Сборка](#запуск-из-исходников) · [Документация](docs/README.md) · [Руководство](docs/GUIDE.md) · [История изменений](CHANGELOG.md)

![Демонстрация каталога Glass с поиском и постерами](docs/showcase/capfilms.png)

## Возможности

| Задача | Как её решить |
| --- | --- |
| Подобрать фильм | Отберите жанр, отсортируйте фильмы по рейтингу и откройте карточку с синопсисом и трейлером. |
| Обновить каталог | Дважды щёлкните по строке в Desk, измените данные или замените постер. |
| Сравнить жанры | Откройте аналитику и выберите одну из восьми диаграмм. |
| Подготовить отчёт | Выберите один из восьми отчётов или экспортируйте выборку в Excel, CSV или TXT. |
| Изучить SQL | Проверьте запросы на учебной копии базы. |

### Демонстрация интерфейса Glass

| Жанры | Аналитика | SQL-запросы |
| --- | --- | --- |
| [![Жанры](docs/showcase/capgenres.png)](docs/showcase/capgenres.png) | [![Аналитика](docs/showcase/capreports.png)](docs/showcase/capreports.png) | [![SQL](docs/showcase/capsql.png)](docs/showcase/capsql.png) |

## Архитектура

Приложение написано на Object Pascal. Табличный режим использует VCL, а Glass отображает HTML, CSS и JavaScript через WebView2. Оба интерфейса работают с Microsoft Access через ADO.

[Формы](Source/Forms/) · [Данные](Source/Data/) · [Сервисы](Source/Services/) · [Интерфейс Glass](UI/) · [Тесты](Tests/)

## Запуск из исходников

Понадобятся Windows, Delphi 12 с поддержкой Win64 и 64-разрядный провайдер Microsoft ACE OLE DB. Проект пробует версии провайдера 12.0 и 16.0.

Для Glass также нужен Microsoft Edge WebView2 Runtime. В PowerShell выполните команды из папки, в которой ещё нет каталога Cinema.

```powershell
git clone --branch design/glass --single-branch https://github.com/Artem56x/oop-practice-cinema.git Cinema
Set-Location Cinema
.\Setup-Glass.cmd
```

Сценарий загружает WebView2Loader.dll x64 из пакета Microsoft.Web.WebView2 через NuGet, проверяет подпись и архитектуру скачанного файла и размещает загрузчик в Win64/Debug и Win64/Release. Для этого нужен интернет. Если около Practice.exe нет DLL, приложение открывает таблицу. Закройте программу, запустите Setup-Glass.cmd и повторите запуск.

1. Откройте `Practice.dproj` в Delphi. Выберите Win64 и Release.
2. Выполните **Project → Build Practice**, затем нажмите **F9**.
3. Сверьте путь в строке состояния. В исходном наборе 21 фильм и 9 жанров. В папке `Photo` находится 21 постер.

Локальные видео из папки `Trailers` в репозиторий не входят. Для просмотра по ссылкам YouTube нужен интернет.

## Автор

**[Дудник Артём Сергеевич](https://github.com/Artem56x)** · ВТГК · 24-ИС-1  
Учебная практика по объектно-ориентированному программированию. Вариант № 6 «Кинотеатр».
