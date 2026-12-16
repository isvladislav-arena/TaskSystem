unit uDM;

interface

uses
  System.SysUtils, System.Classes, System.Generics.Collections, System.JSON,
  System.Net.HttpClient, System.Net.URLClient,
  uModels;

type
  {
    Сервис доступа к API информационной системы.
    Все методы синхронные — вызывать из фонового потока (TTask.Run),
    затем обновлять интерфейс через TThread.Queue.
  }
  TDM = class(TDataModule)
  private
    FToken: string;
    FEmployee: TEmployeeInfo;
    FBaseURL: string;
    FLastStatusCode: Integer;
    function AuthHeaders: TArray<TNameValuePair>;
  public
    constructor Create(AOwner: TComponent); override;

    property BaseURL: string read FBaseURL write FBaseURL;
    property Token: string read FToken write FToken;
    property Employee: TEmployeeInfo read FEmployee;
    { HTTP-код последнего ответа (0 — ответа не было) }
    property LastStatusCode: Integer read FLastStatusCode;

    function Login(const ALogin, APassword: string; out AError: string): Boolean;
    function Logout(out AError: string): Boolean;
    function LoadTasks(const AStatus: string; out ATasks: TArray<TTaskItem>;
      out AError: string): Boolean;
    function LoadTask(const AId: Integer; out ATask: TTaskItem;
      out AError: string): Boolean;
  end;

function JsonStr(AObj: TJSONObject; const AName: string): string;
function JsonInt(AObj: TJSONObject; const AName: string; ADefault: Integer = 0): Integer;

implementation

{$R *.dfm}

function JsonStr(AObj: TJSONObject; const AName: string): string;
var
  V: TJSONValue;
begin
  Result := '';
  if AObj = nil then
    Exit;
  V := AObj.GetValue(AName);
  if V is TJSONString then
    Result := V.Value;
end;

function JsonInt(AObj: TJSONObject; const AName: string; ADefault: Integer): Integer;
var
  V: TJSONValue;
begin
  Result := ADefault;
  if AObj = nil then
    Exit;
  V := AObj.GetValue(AName);
  if V is TJSONNumber then
    Result := Trunc((V as TJSONNumber).AsInt);
end;

function ParseTask(AObj: TJSONObject): TTaskItem;
var
  V: TJSONValue;
begin
  Result.Id := JsonInt(AObj, 'id');
  Result.ProjectName := JsonStr(AObj, 'project_name');
  Result.Name := JsonStr(AObj, 'name');
  Result.DateCreated := JsonStr(AObj, 'date_created');
  Result.DeadlinePlan := JsonStr(AObj, 'deadline_plan');
  Result.DeadlineFact := JsonStr(AObj, 'deadline_fact');
  Result.Description := JsonStr(AObj, 'description');
  Result.Priority := JsonStr(AObj, 'priority');
  Result.Progress := JsonInt(AObj, 'progress');
  Result.Employees := JsonStr(AObj, 'employees');
  Result.IsOverdue := False;
  V := AObj.GetValue('overdue');
  if V is TJSONTrue then
    Result.IsOverdue := True;
end;

{ TDM }

constructor TDM.Create(AOwner: TComponent);
begin
  inherited;
  // Адрес API веб-интерфейса.
  // Продакшн: http://195.208.92.81/task/api
  // Для Android-эмулятора при отладке на локальной машине: http://10.0.2.2:8080/api
  FBaseURL := 'http://195.208.92.81/task/api';
  FToken := '';
  FLastStatusCode := 0;
  FillChar(FEmployee, SizeOf(FEmployee), 0);
end;

function TDM.AuthHeaders: TArray<TNameValuePair>;
begin
  Result := [];
  if FToken <> '' then
  begin
    // Authorization — стандартный способ; X-Api-Token — запасной,
    // на случай если прокси/Apache не передаёт Authorization в PHP.
    Result := [TNameValuePair.Create('Authorization', 'Bearer ' + FToken),
               TNameValuePair.Create('X-Api-Token', FToken)];
  end;
end;

function TDM.Login(const ALogin, APassword: string; out AError: string): Boolean;
var
  HTTP: THTTPClient;
  Body: TStringStream;
  Resp: IHTTPResponse;
  Root, Data, Emp: TJSONObject;
  Ok: Boolean;
begin
  Result := False;
  AError := '';
  FLastStatusCode := 0;
  Root := nil;
  Data := nil;
  Emp := nil;
  HTTP := THTTPClient.Create;
  try
    try
      HTTP.ConnectionTimeout := 10000;
      HTTP.ResponseTimeout := 20000;

      Body := TStringStream.Create(
        Format('{"login":%s,"password":%s}',
          [TJSONString.Create(ALogin).ToJSON, TJSONString.Create(APassword).ToJSON]),
        TEncoding.UTF8);
      try
        Resp := HTTP.Post(FBaseURL + '/login.php', Body, nil,
          [TNameValuePair.Create('Content-Type', 'application/json')]);
      finally
        Body.Free;
      end;

      FLastStatusCode := Resp.StatusCode;
      if Resp.StatusCode <> 200 then
      begin
        AError := Format('Ошибка сервера (HTTP %d)', [Resp.StatusCode]);
        Exit;
      end;

      Root := TJSONObject.ParseJSONValue(Resp.ContentAsString(TEncoding.UTF8)) as TJSONObject;
      try
        Ok := False;
        if Root <> nil then
          Root.TryGetValue<Boolean>('ok', Ok);
        if (Root = nil) or not Ok then
        begin
          AError := JsonStr(Root, 'error');
          if AError = '' then
            AError := 'Неверный логин или пароль.';
          Exit;
        end;

        Data := Root.GetValue('data') as TJSONObject;
        FToken := JsonStr(Data, 'token');
        Emp := Data.GetValue('employee') as TJSONObject;
        FEmployee.Id := JsonInt(Emp, 'id');
        FEmployee.FullName := JsonStr(Emp, 'full_name');
        FEmployee.Position := JsonStr(Emp, 'position');
        FEmployee.Phone := JsonStr(Emp, 'phone');
        FEmployee.Email := JsonStr(Emp, 'email');
        FEmployee.Login := JsonStr(Emp, 'login');
        Result := True;
      finally
        Root.Free;
      end;
    except
      on E: Exception do
        AError := 'Нет соединения: ' + E.Message;
    end;
  finally
    HTTP.Free;
  end;
end;

function TDM.Logout(out AError: string): Boolean;
var
  HTTP: THTTPClient;
  Resp: IHTTPResponse;
begin
  Result := False;
  AError := '';
  FLastStatusCode := 0;
  if FToken = '' then
  begin
    Result := True;
    Exit;
  end;
  HTTP := THTTPClient.Create;
  try
    try
      HTTP.ConnectionTimeout := 8000;
      HTTP.ResponseTimeout := 12000;
      Resp := HTTP.Post(FBaseURL + '/logout.php', TStream(nil), nil, AuthHeaders);
      FLastStatusCode := Resp.StatusCode;
      Result := Resp.StatusCode = 200;
    except
      on E: Exception do
        AError := E.Message;
    end;
  finally
    HTTP.Free;
  end;
  FToken := '';
end;

function TDM.LoadTasks(const AStatus: string; out ATasks: TArray<TTaskItem>;
  out AError: string): Boolean;
var
  HTTP: THTTPClient;
  Resp: IHTTPResponse;
  Root, Data: TJSONObject;
  Arr: TJSONArray;
  I: Integer;
  Ok: Boolean;
begin
  Result := False;
  AError := '';
  FLastStatusCode := 0;
  SetLength(ATasks, 0);
  HTTP := THTTPClient.Create;
  try
    try
      HTTP.ConnectionTimeout := 10000;
      HTTP.ResponseTimeout := 20000;
      Resp := HTTP.Get(FBaseURL + '/tasks.php?status=' + AStatus, nil, AuthHeaders);
      FLastStatusCode := Resp.StatusCode;
      if Resp.StatusCode <> 200 then
      begin
        AError := Format('Ошибка сервера (HTTP %d)', [Resp.StatusCode]);
        Exit;
      end;

      Root := TJSONObject.ParseJSONValue(Resp.ContentAsString(TEncoding.UTF8)) as TJSONObject;
      try
        Ok := False;
        if Root <> nil then
          Root.TryGetValue<Boolean>('ok', Ok);
        if (Root = nil) or not Ok then
        begin
          AError := JsonStr(Root, 'error');
          Exit;
        end;
        Data := Root.GetValue('data') as TJSONObject;
        Arr := Data.GetValue('tasks') as TJSONArray;
        if Arr <> nil then
        begin
          SetLength(ATasks, Arr.Count);
          for I := 0 to Arr.Count - 1 do
            ATasks[I] := ParseTask(Arr.Items[I] as TJSONObject);
        end;
        Result := True;
      finally
        Root.Free;
      end;
    except
      on E: Exception do
        AError := 'Нет соединения: ' + E.Message;
    end;
  finally
    HTTP.Free;
  end;
end;

function TDM.LoadTask(const AId: Integer; out ATask: TTaskItem;
  out AError: string): Boolean;
var
  HTTP: THTTPClient;
  Resp: IHTTPResponse;
  Root, Data: TJSONObject;
  Ok: Boolean;
begin
  Result := False;
  AError := '';
  FLastStatusCode := 0;
  HTTP := THTTPClient.Create;
  try
    try
      HTTP.ConnectionTimeout := 10000;
      HTTP.ResponseTimeout := 20000;
      Resp := HTTP.Get(FBaseURL + '/tasks.php?id=' + AId.ToString, nil, AuthHeaders);
      FLastStatusCode := Resp.StatusCode;
      if Resp.StatusCode <> 200 then
      begin
        AError := Format('Ошибка сервера (HTTP %d)', [Resp.StatusCode]);
        Exit;
      end;
      Root := TJSONObject.ParseJSONValue(Resp.ContentAsString(TEncoding.UTF8)) as TJSONObject;
      try
        Ok := False;
        if Root <> nil then
          Root.TryGetValue<Boolean>('ok', Ok);
        if (Root = nil) or not Ok then
        begin
          AError := JsonStr(Root, 'error');
          Exit;
        end;
        Data := Root.GetValue('data') as TJSONObject;
        ATask := ParseTask(Data);
        Result := True;
      finally
        Root.Free;
      end;
    except
      on E: Exception do
        AError := 'Нет соединения: ' + E.Message;
    end;
  finally
    HTTP.Free;
  end;
end;

end.
