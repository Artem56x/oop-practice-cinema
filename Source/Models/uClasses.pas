unit uClasses;

interface

uses
  System.SysUtils;

type
  // Класс фильма
  TFilm = class
  private
    FTitle: string;
    FDirector: string;
    FReleaseYear: Integer;
    FDurationMin: Integer;
    FRating: Double;

  public
    // Создание объекта фильма
    constructor Create(
      ATitle: string;
      ADirector: string;
      AReleaseYear: Integer;
      ADurationMin: Integer;
      ARating: Double
    );

    // Получение информации о фильме
    function GetInfo: string;
  end;

implementation

// Инициализация полей фильма
constructor TFilm.Create(
  ATitle: string;
  ADirector: string;
  AReleaseYear: Integer;
  ADurationMin: Integer;
  ARating: Double
);
begin
  inherited Create;

  FTitle := ATitle;
  FDirector := ADirector;
  FReleaseYear := AReleaseYear;
  FDurationMin := ADurationMin;
  FRating := ARating;
end;

// Формирование строки с информацией о фильме
function TFilm.GetInfo: string;
begin
  Result := Format(
    'Название: %s | Режиссёр: %s | Год: %d | ' +
    'Длительность: %d мин | Рейтинг: %.1f',
    [
      FTitle,
      FDirector,
      FReleaseYear,
      FDurationMin,
      FRating
    ]
  );
end;

end.
