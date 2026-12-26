unit uCinemaMenu;

interface

uses System.Classes, Vcl.Forms;

type
  TCinemaAction = (cmOpenDB, cmExcel, cmCSV, cmTXT, cmExit,
    cmFilms, cmGenres, cmAdd, cmCard, cmDelete, cmSearch, cmFilters,
    cmReset, cmQueries, cmPractice, cmReport, cmAnalytics, cmAbout);

procedure InstallCinemaMenu(Host: TForm; Online: Boolean; Handler: TNotifyEvent);
procedure OpenDatabaseWindow(Host: TForm; const CurrentFile: string);

implementation

uses System.SysUtils, Winapi.Windows, Winapi.ShellAPI, Vcl.Menus, Vcl.Dialogs;

procedure InstallCinemaMenu(Host: TForm; Online: Boolean; Handler: TNotifyEvent);
var
  Main: TMainMenu;
  Section: TMenuItem;

  procedure StartSection(const Title: string);
  begin
    Section := TMenuItem.Create(Main);
    Section.Caption := Title;
    Main.Items.Add(Section);
  end;

  procedure Command(const Title: string; Action: TCinemaAction);
  var
    Item: TMenuItem;
  begin
    Item := TMenuItem.Create(Main);
    Item.Caption := Title;
    Item.Tag := Ord(Action);
    Item.Enabled := Online or (Action in [cmOpenDB, cmPractice, cmAbout, cmExit]);
    Item.OnClick := Handler;
    Section.Add(Item);
  end;

  procedure Separator;
  var
    Item: TMenuItem;
  begin
    Item := TMenuItem.Create(Main);
    Item.Caption := '-';
    Section.Add(Item);
  end;

begin
  Main := TMainMenu.Create(Host);
  Main.AutoHotkeys := maManual;
  StartSection('Файл');
  Command('Открыть базу в новом окне…', cmOpenDB);
  Separator;
  Command('Экспорт каталога в Excel…', cmExcel);
  Command('Экспорт каталога в CSV…', cmCSV);
  Command('Экспорт каталога в TXT…', cmTXT);
  Separator;
  Command('Выход', cmExit);

  StartSection('Каталог');
  Command('Фильмы', cmFilms);
  Command('Жанры', cmGenres);
  Separator;
  Command('Добавить фильм…', cmAdd);
  Command('Карточка фильма…', cmCard);
  Command('Удалить фильм…', cmDelete);
  Separator;
  Command('Поиск', cmSearch);
  Command('Показать фильтры', cmFilters);
  Command('Сбросить условия', cmReset);
  Separator;
  Command('SQL-запросы', cmQueries);
  Command('Практика ООП в памяти', cmPractice);

  StartSection('Отчёты');
  Command('Отчёт по каталогу…', cmReport);
  Command('Аналитика', cmAnalytics);

  StartSection('Справка');
  Command('О программе…', cmAbout);
  Host.Menu := Main;
end;

// Новое окно получает собственный модуль данных. Путь в INI не меняется.
procedure OpenDatabaseWindow(Host: TForm; const CurrentFile: string);
var
  D: TOpenDialog;
  Args, FileName: string;
begin
  D := TOpenDialog.Create(Host);
  try
    D.Title := 'Открыть каталог в новом окне Cinema';
    D.Filter := 'База Microsoft Access (*.accdb)|*.accdb';
    D.Options := [ofFileMustExist, ofPathMustExist, ofNoChangeDir, ofEnableSizing];
    if CurrentFile <> '' then D.InitialDir := ExtractFileDir(CurrentFile);
    if not D.Execute then Exit;
    FileName := ExpandFileName(D.FileName);
    if not SameText(ExtractFileExt(FileName), '.accdb') or
       SameText(ExtractFileName(FileName), 'study.accdb') then
      raise Exception.Create('Выберите основную базу .accdb. Учебная копия предназначена для SQL.');
    if (CurrentFile <> '') and SameText(FileName, ExpandFileName(CurrentFile)) then
    begin
      ShowMessage('Этот каталог уже открыт.');
      Exit;
    end;
    Args := '--cinema-db "' + FileName + '"';
    if NativeInt(ShellExecute(Host.Handle, 'open', PChar(ParamStr(0)),
      PChar(Args), nil, SW_SHOWNORMAL)) <= 32 then
      raise Exception.Create('Windows не удалось запустить новое окно Cinema.');
  finally
    D.Free;
  end;
end;

end.
