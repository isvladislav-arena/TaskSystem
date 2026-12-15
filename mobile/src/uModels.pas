unit uModels;

interface

uses
  System.SysUtils, System.UITypes, FMX.Graphics;

type
  { Сотрудник (публичные данные, без пароля) }
  TEmployeeInfo = record
    Id: Integer;
    FullName: string;
    Position: string;
    Phone: string;
    Email: string;
    Login: string;
  end;

  { Карточка задачи — как её отдаёт API }
  TTaskItem = record
    Id: Integer;
    ProjectName: string;
    Name: string;
    DateCreated: string;   // 'YYYY-MM-DD'
    DeadlinePlan: string;  // 'YYYY-MM-DD' или ''
    DeadlineFact: string;  // 'YYYY-MM-DD' или ''
    Description: string;
    Priority: string;      // low / medium / high / critical
    Progress: Integer;     // 0..100
    Employees: string;     // ФИО ответственных через запятую
    IsOverdue: Boolean;
  end;

{ Человекочитаемое название приоритета }
function PriorityLabel(const ACode: string): string;

{ Цвет бейджа приоритета }
function PriorityColor(const ACode: string): TAlphaColor;

{ 'YYYY-MM-DD' -> 'ДД.ММ.YYYY', либо '—' }
function FormatDateRu(const AValue: string): string;

implementation

function PriorityLabel(const ACode: string): string;
begin
  if SameText(ACode, 'low') then
    Result := 'Низкий'
  else if SameText(ACode, 'medium') then
    Result := 'Средний'
  else if SameText(ACode, 'high') then
    Result := 'Высокий'
  else if SameText(ACode, 'critical') then
    Result := 'Критический'
  else
    Result := ACode;
end;

function PriorityColor(const ACode: string): TAlphaColor;
begin
  if SameText(ACode, 'low') then
    Result := TAlphaColorRec.Dodgerblue
  else if SameText(ACode, 'medium') then
    Result := TAlphaColorRec.Mediumseagreen
  else if SameText(ACode, 'high') then
    Result := TAlphaColorRec.Darkorange
  else if SameText(ACode, 'critical') then
    Result := TAlphaColorRec.Crimson
  else
    Result := TAlphaColorRec.Gray;
end;

function FormatDateRu(const AValue: string): string;
var
  Y, M, D: Integer;
begin
  Result := '—';
  if Length(AValue) < 10 then
    Exit;
  try
    Y := StrToInt(Copy(AValue, 1, 4));
    M := StrToInt(Copy(AValue, 6, 2));
    D := StrToInt(Copy(AValue, 9, 2));
    Result := Format('%s.%s.%4d', [Format('%2.2d', [D]), Format('%2.2d', [M]), Y]);
  except
    Result := AValue;
  end;
end;

end.
