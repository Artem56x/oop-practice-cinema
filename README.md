![Cinema 2.0 · Glass & Desk Edition](docs/showcase/cinema.svg)

[![Релиз](https://img.shields.io/github/v/release/Artem56x/oop-practice-cinema?label=release&color=57d5bf)](https://github.com/Artem56x/oop-practice-cinema/releases/latest)
![Delphi 12](https://img.shields.io/badge/Delphi-12-c94b62)
![Windows x64](https://img.shields.io/badge/Windows-x64-4285d4)
![WebView2](https://img.shields.io/badge/Glass-WebView2-319c96)
![VCL](https://img.shields.io/badge/Desk-VCL-8571c8)
![Access](https://img.shields.io/badge/ADO-MS_Access-a83854)

# Cinema 2.0

Один каталог для двух задач. В **Glass** можно выбрать фильм по постеру, прочитать синопсис и посмотреть трейлер. В **Desk** удобно сравнить записи и обновить данные. Изменения сохраняются в общей базе Microsoft Access.

[Релиз v1.0.0](https://github.com/Artem56x/oop-practice-cinema/releases/tag/v1.0.0) · [Галерея](#галерея) · [Сборка](#запуск-из-исходников) · [Документация](docs/README.md) · [Руководство](docs/GUIDE.md) · [История изменений](CHANGELOG.md)

[![Главная Glass с трейлером, рейтингами и коллекцией](docs/showcase/glass-home.webp)](docs/showcase/glass-home.webp)

## Обновление Cinema Studio

В Glass переключатель внизу левой панели открывает инструменты управления. В этом режиме значок таблицы ведёт в Desk. Для возврата выберите «Кинотеатр». Светлую или тёмную тему Desk можно выбрать под кнопкой «Все команды».

Фоны находятся в [Backdrops](Backdrops/). Имя файла соответствует номеру фильма, например `film_003.jpg`. [Источники изображений](Backdrops/Sources.txt). Галерея ниже показывает предыдущую версию интерфейса.

## Glass и Desk

| | Glass | Desk |
| --- | --- | --- |
| Просмотр | Баннер с трейлером, постеры и избранное | Таблица с сортировкой и панель выбранного фильма |
| Карточка | Синопсис, трейлер и подборка по жанру | Двойной щелчок по строке открывает форму редактирования |
| Запуск | Требует WebView2 и загрузчик x64 | Доступен и без WebView2 |

Режим можно сменить в верхнем меню.

## Возможности

| Задача | Как её решить |
| --- | --- |
| Подобрать фильм | Отберите жанр, отсортируйте фильмы по рейтингу и откройте карточку с синопсисом и трейлером. |
| Обновить каталог | Дважды щёлкните по строке в Desk, измените данные или замените постер. |
| Сравнить жанры | Откройте аналитику и выберите одну из восьми диаграмм. |
| Подготовить отчёт | Выберите один из восьми отчётов или экспортируйте выборку в Excel, CSV или TXT. |
| Изучить SQL | Проверьте запросы на учебной копии базы. |

## Галерея

**«Человек-паук: Новый день» в двух режимах.** В Glass длительность показана как 2 ч 25 мин. В редакторе Desk та же запись содержит 145 минут. Нажмите на любой снимок, чтобы рассмотреть детали.

| Glass · просмотр и трейлер | Desk · редактирование |
| :---: | :---: |
| [![Карточка фильма в Glass](docs/showcase/glass-card.webp)](docs/showcase/glass-card.webp) | [![Редактор фильма в Desk](docs/showcase/desk-edit.webp)](docs/showcase/desk-edit.webp) |

<details open>
<summary><strong>Desk Edition · фильмотека</strong></summary>

Выберите строку, чтобы увидеть постер и параметры фильма справа. Двойной щелчок открывает редактор.

[![Таблица Desk с выбранным фильмом и панелью просмотра](docs/showcase/desk-library.webp)](docs/showcase/desk-library.webp)

</details>

<details>
<summary><strong>Glass Edition · каталог, жанры, аналитика и SQL</strong></summary>

[![Каталог фильмов Glass](docs/showcase/capfilms.png)](docs/showcase/capfilms.png)

| Жанры | Аналитика | SQL-запросы |
| --- | --- | --- |
| [![Жанры](docs/showcase/capgenres.png)](docs/showcase/capgenres.png) | [![Аналитика](docs/showcase/capreports.png)](docs/showcase/capreports.png) | [![SQL](docs/showcase/capsql.png)](docs/showcase/capsql.png) |

</details>

## Архитектура

Оба интерфейса передают действия пользователя приложению на Object Pascal. Delphi выполняет запросы через ADO. Встроенная страница Glass обменивается сообщениями с Delphi через WebView2.

```mermaid
flowchart LR
    G["Glass · HTML / JS"] <-->|WebView2| P["Delphi 12"]
    D["Desk · VCL"] <--> P
    P <-->|ADO| B[("Access · base.accdb")]
    P --> R["Отчёты и экспорт"]
```

### Где искать код

| Каталог | Назначение |
| --- | --- |
| [Source/Forms](Source/Forms/) и [Source/Frames](Source/Frames/) | Окна приложения и разделы табличного режима |
| [UI](UI/) | Разметка и логика Glass |
| [Source/Data](Source/Data/) | Подключение к базе и SQL-запросы |
| [Source/Services](Source/Services/) | Трейлеры, аналитика, отчёты и экспорт |
| [Tests](Tests/) | Проверка работы с трейлерами |
| [docs](docs/README.md) | Руководство, уроки и описания выпусков |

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

## Разработка

[![Последний коммит](https://img.shields.io/github/last-commit/Artem56x/oop-practice-cinema?label=last%20commit)](https://github.com/Artem56x/oop-practice-cinema/commits/design/glass/)
![Размер репозитория](https://img.shields.io/github/repo-size/Artem56x/oop-practice-cinema?label=repo%20size)

[План развития](docs/ROADMAP.md) · [Материалы практики](docs/lessons/) · [Описание v1.0.0](docs/releases/RELEASE-v1.0.0.md)

## Автор

**[Дудник Артём Сергеевич](https://github.com/Artem56x)** · ВТГК · 24-ИС-1  
Учебная практика по объектно-ориентированному программированию. Вариант № 6 «Кинотеатр».
