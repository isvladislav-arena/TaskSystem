unit uMainForm;

interface

uses
  System.SysUtils, System.Types, System.UITypes, System.Classes, System.Generics.Collections,
  System.Threading, System.StrUtils,
  FMX.Types, FMX.Controls, FMX.Forms, FMX.Graphics, FMX.StdCtrls, FMX.Objects,
  FMX.Edit, FMX.Layouts, FMX.ListView, FMX.ListView.Appearances,
  FMX.Platform, FMX.FontManager, FMX.Dialogs,
  {$IFDEF MSWINDOWS}
  FMX.Platform.Screen.Win,
  {$ENDIF}
  uModels, uDM, uTaskDetailForm,
  System.IOUtils, FMX.ListView.Types, FMX.ListView.Adapters.Base,
  FMX.Controls.Presentation;

type
  TMainForm = class(TForm)
  published
    { Компоненты и обработчики, на которые ссылается uMainForm.fmx.
      Стриминг связывает только опубликованные члены: иначе обработчики
      не находятся (EReadError «Invalid property value»), а компоненты
      остаются nil (Access Violation при первом обращении). }

    { Шапка }
    HeaderRect: TRectangle;
    LogoImage: TImage;
    LogoLabel: TLabel;
    DividerRect: TRectangle;
    TitleLabel: TLabel;
    ButtonBar: TLayout;
    BtnRefresh: TRectangle;
    LblRefresh: TLabel;
    BtnExit: TRectangle;
    LblExit: TLabel;

    { Пользователь и фильтры }
    UserPanel: TRectangle;
    UserNameLabel: TLabel;
    FilterBar: TLayout;
    BtnActive: TRectangle;
    LblActive: TLabel;
    BtnDone: TRectangle;
    LblDone: TLabel;
    BtnAll: TRectangle;
    LblAll: TLabel;

    { Список задач }
    TaskList: TListView;
    StatusLabel: TLabel;

    { Панель входа }
    LoginPanel: TRectangle;
    LoginTitle: TLabel;
    LoginLabel: TLabel;
    EditLogin: TEdit;
    PasswordLabel: TLabel;
    EditPassword: TEdit;
    BtnLogin: TRectangle;
    LblLogin: TLabel;
    LoginErrorLabel: TLabel;
    Busy: TAniIndicator;

    { Обработчики }
    procedure FormCreate(Sender: TObject);
    procedure ListClick(Sender: TObject);
  private
    FDM: TDM;
    FFilter: string;            // active | done | all
    FIds: TList<Integer>;       // id задач по индексам списка

    procedure RegisterAppFonts;
    procedure ApplyLogo;
    procedure DoLogin(Sender: TObject);
    procedure DoLogout(Sender: TObject);
    procedure DoRefresh(Sender: TObject);
    procedure FilterClick(Sender: TObject);
    procedure SetBusy(const ABusy: Boolean);
    procedure ShowError(const AMsg: string);
    procedure ShowLogin;
    procedure HideLogin;
    procedure SaveSession;
    procedure ClearSession;
    procedure LoadSession;
    function SessionPath: string;
    { Положение главного окна (только Windows) }
    function WindowPosPath: string;
    procedure CenterOnPrimaryScreen;
    function RestoreWindowPosition: Boolean;
    procedure SaveWindowPosition;
    procedure ApplyFilterHighlight;
    procedure FillList(const ATasks: TArray<TTaskItem>);
    procedure RefreshTasks(Sender: TObject);
    { --- ВРЕМЕННАЯ ДИАГНОСТИКА (удалить после отладки) --- }
    procedure DiagLog(const AMsg: string);
    function DiagHitName(const AX, AY: Single): string;
    function DiagDump: string;
    procedure ScheduleDiagDump;
    function DiagProbe: string;
    procedure FormMouseDownDiag(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Single);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
  end;

var
  MainForm: TMainForm;

implementation

{$R *.fmx}

constructor TMainForm.Create(AOwner: TComponent);
begin
  inherited;
  FIds := TList<Integer>.Create;
  FDM := TDM.Create(Self);
  FFilter := 'active';
end;

destructor TMainForm.Destroy;
begin
  {$IFDEF MSWINDOWS}
  // Последняя позиция окна сохраняется при выходе из приложения
  SaveWindowPosition;
  {$ENDIF}
  FIds.Free;
  FDM.Free;
  inherited;
end;

{ ---------- Инициализация (форма уже загружена из uMainForm.fmx) ---------- }

procedure TMainForm.FormCreate(Sender: TObject);
begin
  // Положение главного окна (только Windows): при первом запуске окно
  // центрируется относительно главного (первого) экрана, при последующих —
  // возвращается на последнюю сохранённую позицию. Position = DesktopCenter
  // в .fmx нужен мобильным платформам, поэтому здесь он отключается.
  {$IFDEF MSWINDOWS}
  Position := TFormPosition.Designed;
  if not RestoreWindowPosition then
    CenterOnPrimaryScreen;
  {$ENDIF}

  // Навигация: визуальная часть кнопок — в .fmx, обработчики — здесь
  BtnRefresh.OnClick := DoRefresh;
  BtnExit.OnClick := DoLogout;
  BtnLogin.OnClick := DoLogin;
  BtnActive.OnClick := FilterClick;
  BtnDone.OnClick := FilterClick;
  BtnAll.OnClick := FilterClick;

  RegisterAppFonts;
  ApplyLogo;
  ApplyFilterHighlight;
  LoadSession;

  { --- ВРЕМЕННАЯ ДИАГНОСТИКА (удалить после отладки) --- }
  OnMouseDown := FormMouseDownDiag;
  try
    Caption := Caption + '  |  ' + DiagProbe;
  except
  end;
  try
    DiagLog(DiagDump);
  except
  end;
  ScheduleDiagDump;
end;

{ Регистрация шрифта Exo 2 (кириллица) в рантайме.
  TTF должен лежать рядом с исполняемым файлом (папка assets) или в каталоге
  документов. Если файла нет — приложение работает с системным шрифтом,
  на логику это не влияет. }
procedure TMainForm.RegisterAppFonts;
var
  Candidates: TArray<string>;
  I: Integer;
  FontManager: IFMXFontManagerService;
begin
  if not TPlatformServices.Current.SupportsPlatformService(
    IFMXFontManagerService, FontManager) then
    Exit;
  Candidates := [
    System.IOUtils.TPath.Combine('assets', 'Exo2-Regular.ttf'),
    System.IOUtils.TPath.Combine('assets', 'Exo2-Bold.ttf'),
    System.IOUtils.TPath.Combine(ExtractFilePath(ParamStr(0)), 'assets', 'Exo2-Regular.ttf'),
    System.IOUtils.TPath.Combine(ExtractFilePath(ParamStr(0)), 'assets', 'Exo2-Bold.ttf'),
    System.IOUtils.TPath.Combine(System.IOUtils.TPath.GetDocumentsPath, 'Exo2-Regular.ttf'),
    System.IOUtils.TPath.Combine(System.IOUtils.TPath.GetDocumentsPath, 'Exo2-Bold.ttf')
  ];
  for I := 0 to High(Candidates) do
  begin
    if FileExists(Candidates[I]) then
    begin
      try
        FontManager.AddCustomFontFromFile(Candidates[I]);
      except
        // шрифт не зарегистрировался — пропускаем, приложение продолжит работу
      end;
    end;
  end;
end;

{ Логотип из файла assets/logo.png; если файла нет — текстовая надпись }
procedure TMainForm.ApplyLogo;
var
  Candidates: TArray<string>;
  I: Integer;
begin
  Candidates := [
    System.IOUtils.TPath.Combine('assets', 'logo.png'),
    System.IOUtils.TPath.Combine(System.IOUtils.TPath.GetDocumentsPath, 'logo.png'),
    System.IOUtils.TPath.Combine(ExtractFilePath(ParamStr(0)), 'assets', 'logo.png'),
    System.IOUtils.TPath.Combine(ExtractFilePath(ParamStr(0)), 'logo.png')
  ];
  for I := 0 to High(Candidates) do
  begin
    if FileExists(Candidates[I]) then
    begin
      try
        LogoImage.Bitmap.LoadFromFile(Candidates[I]);
        LogoImage.Visible := True;
        LogoLabel.Visible := False;
        Exit;
      except
        // файл найден, но не читается — пробуем следующий
      end;
    end;
  end;
  LogoImage.Visible := False;
  LogoLabel.Visible := True;
end;

{ ---------- Сессия ---------- }

function TMainForm.SessionPath: string;
begin
  Result := System.IOUtils.TPath.Combine(System.IOUtils.TPath.GetDocumentsPath, 'taskmobile_session.txt');
end;

procedure TMainForm.SaveSession;
begin
  try
    TFile.WriteAllText(SessionPath,
      FDM.Token + sLineBreak + FDM.Employee.Login + sLineBreak);
  except
    // сохранение сессии не критично
  end;
end;

procedure TMainForm.ClearSession;
begin
  try
    if FileExists(SessionPath) then
      TFile.Delete(SessionPath);
  except
  end;
end;

procedure TMainForm.LoadSession;
var
  Lines: TArray<string>;
begin
  if FileExists(SessionPath) then
  begin
    try
      Lines := TFile.ReadAllText(SessionPath).Split([sLineBreak]);
      if Length(Lines) >= 1 then
        FDM.Token := Lines[0].Trim;
      // Считаем, что сессия жива; если сервер ответит 401, RefreshTasks
      // сам очистит сессию и покажет панель входа.
      HideLogin;
      RefreshTasks(nil);
      Exit;
    except
    end;
  end;
  ShowLogin;
end;

{ ---------- Положение главного окна (Windows) ---------- }

function TMainForm.WindowPosPath: string;
begin
  Result := System.IOUtils.TPath.Combine(
    System.IOUtils.TPath.GetDocumentsPath, 'taskmobile_window.txt');
end;

{ Центрирование окна на главном (первом) экране }
procedure TMainForm.CenterOnPrimaryScreen;
var
  Md: IFMXMultiDisplayService;
  Scr: IFMXScreenService;
  D: TDisplay;
  I: Integer;
  L, T: Single;
  Done: Boolean;
begin
  Done := False;
  { GetScreenSize возвращает размер ВСЕГО виртуального десктопа (все мониторы),
    поэтому центрировать по нему нельзя - окно уезжает на второй монитор.
    Берём рабочую область главного (Primary) монитора. }
  try
    if TPlatformServices.Current.SupportsPlatformService(IFMXMultiDisplayService, Md) then
      for I := 0 to Md.DisplayCount - 1 do
      begin
        D := Md.GetDisplay(I);
        if D.Primary and (D.Workarea.Width > 0) and (D.Workarea.Height > 0) then
        begin
          L := D.Workarea.Left + (D.Workarea.Width - Width) / 2;
          T := D.Workarea.Top + (D.Workarea.Height - Height) / 2;
          Done := True;
          Break;
        end;
      end;
  except
    Done := False;
  end;
  if not Done then
  begin
    if TPlatformServices.Current.SupportsPlatformService(IFMXScreenService, Scr) then
    begin
      L := (Scr.GetScreenSize.X - Width) / 2;
      T := (Scr.GetScreenSize.Y - Height) / 2;
    end
    else
    begin
      L := 100;
      T := 100;
    end;
  end;
  if L < 0 then
    L := 0;
  if T < 0 then
    T := 0;
  Left := Trunc(L);
  Top := Trunc(T);
end;

{ Возврат последней позиции окна. True — если позиция найдена и применена. }
function TMainForm.RestoreWindowPosition: Boolean;
var
  Lines: TArray<string>;
  L, T: Integer;
  ScreenService: IFMXScreenService;
  Sz: TPointF;
begin
  Result := False;
  if not FileExists(WindowPosPath) then
    Exit;
  try
    Lines := TFile.ReadAllText(WindowPosPath).Split([sLineBreak]);
    if Length(Lines) < 2 then
      Exit;
    L := StrToIntDef(Lines[0].Trim, -1);
    T := StrToIntDef(Lines[1].Trim, -1);
    if (L < 0) or (T < 0) then
      Exit;
    // Применяем только если окно остаётся на главном экране
    if TPlatformServices.Current.SupportsPlatformService(
      IFMXScreenService, ScreenService) then
      Sz := ScreenService.GetScreenSize
    else
    begin
      Sz.X := 1024;
      Sz.Y := 768;
    end;
    if (L > Sz.X - 40) or (T > Sz.Y - 40) then
      Exit;
    Left := L;
    Top := T;
    Result := True;
  except
    Result := False;
  end;
end;

procedure TMainForm.SaveWindowPosition;
begin
  try
    if (Left < -10000) or (Top < -10000) then
      Exit;
    TFile.WriteAllText(WindowPosPath,
      IntToStr(Left) + sLineBreak + IntToStr(Top) + sLineBreak);
  except
    // сохранение позиции не критично
  end;
end;

{ ---------- Вход / выход ---------- }

procedure TMainForm.DoLogin(Sender: TObject);
var
  Login, Password, Err: string;
  Ok: Boolean;
  Work: TProc;
  Ui: TThreadProcedure;
begin
  Login := EditLogin.Text.Trim;
  Password := EditPassword.Text;
  if (Login = '') or (Password = '') then
  begin
    LoginErrorLabel.Text := 'Введите логин и пароль.';
    Exit;
  end;

  LoginErrorLabel.Text := '';
  SetBusy(True);

  // Анонимные методы вынесены в типизированные переменные — так компилятору
  // не нужно выводить их тип в списке аргументов (надёжнее при перегрузках).
  Ui := procedure
    begin
      SetBusy(False);
      if Ok then
      begin
        SaveSession;
        UserNameLabel.Text := FDM.Employee.FullName +
          ' · ' + FDM.Employee.Position;
        HideLogin;
        RefreshTasks(nil);
      end
      else
        LoginErrorLabel.Text := Err;
    end;

  Work := procedure
    begin
      Ok := FDM.Login(Login, Password, Err);
      TThread.Queue(nil, Ui);
    end;

  TTask.Run(Work);
end;

procedure TMainForm.DoLogout(Sender: TObject);
var
  Err: string;
  Work: TProc;
  Ui: TThreadProcedure;
begin
  SetBusy(True);

  Ui := procedure
    begin
      SetBusy(False);
      ClearSession;
      TaskList.Items.Clear;
      UserNameLabel.Text := '';
      ShowLogin;
    end;

  Work := procedure
    begin
      FDM.Logout(Err);
      TThread.Queue(nil, Ui);
    end;

  TTask.Run(Work);
end;

{ ---------- Список задач ---------- }

procedure TMainForm.FillList(const ATasks: TArray<TTaskItem>);
var
  I: Integer;
  Item: TListViewItem;
begin
  TaskList.Items.Clear;
  FIds.Clear;
  for I := 0 to Length(ATasks) - 1 do
  begin
    Item := TaskList.Items.Add;
    FIds.Add(ATasks[I].Id);
    Item.Text := ATasks[I].Name;
    Item.Detail := ATasks[I].ProjectName + ' · ' +
      PriorityLabel(ATasks[I].Priority) + ' · до ' +
      FormatDateRu(ATasks[I].DeadlinePlan) + ' · ' +
      IntToStr(ATasks[I].Progress) + '%' +
      IfThen(ATasks[I].IsOverdue, ' · ПРОСРОЧЕНО', '');
  end;
end;

procedure TMainForm.DoRefresh(Sender: TObject);
begin
  RefreshTasks(nil);
end;

procedure TMainForm.RefreshTasks(Sender: TObject);
var
  Tasks: TArray<TTaskItem>;
  Err: string;
  Ok: Boolean;
  Work: TProc;
  Ui: TThreadProcedure;
begin
  SetBusy(True);

  Ui := procedure
    begin
      SetBusy(False);
      if not Ok then
      begin
        // 401 — токен отсутствует или просрочен: показываем панель входа
        if FDM.LastStatusCode = 401 then
        begin
          ClearSession;
          ShowLogin;
          LoginErrorLabel.Text := 'Сессия истекла. Войдите снова.';
        end
        else
          ShowError(Err);
        Exit;
      end;
      FillList(Tasks);
      if Length(Tasks) = 0 then
        ShowError('Задачи не найдены.')
      else
        StatusLabel.Visible := False;
    end;

  Work := procedure
    begin
      Ok := FDM.LoadTasks(FFilter, Tasks, Err);
      TThread.Queue(nil, Ui);
    end;

  TTask.Run(Work);
end;

procedure TMainForm.FilterClick(Sender: TObject);
begin
  if Sender = BtnActive then
    FFilter := 'active'
  else if Sender = BtnDone then
    FFilter := 'done'
  else
    FFilter := 'all';
  ApplyFilterHighlight;
  RefreshTasks(nil);
end;

{ Фильтры — в фирменной гамме: активный оранжевый, остальные белые }
procedure TMainForm.ApplyFilterHighlight;
begin
  if FFilter = 'active' then
  begin
    BtnActive.Fill.Color := TAlphaColorRec.Orange;
    LblActive.TextSettings.FontColor := TAlphaColorRec.White;
    LblActive.TextSettings.Font.Style := [TFontStyle.fsBold];
  end
  else
  begin
    BtnActive.Fill.Color := TAlphaColorRec.White;
    LblActive.TextSettings.FontColor := TAlphaColorRec.Black;
    LblActive.TextSettings.Font.Style := [];
  end;

  if FFilter = 'done' then
  begin
    BtnDone.Fill.Color := TAlphaColorRec.Orange;
    LblDone.TextSettings.FontColor := TAlphaColorRec.White;
    LblDone.TextSettings.Font.Style := [TFontStyle.fsBold];
  end
  else
  begin
    BtnDone.Fill.Color := TAlphaColorRec.White;
    LblDone.TextSettings.FontColor := TAlphaColorRec.Black;
    LblDone.TextSettings.Font.Style := [];
  end;

  if FFilter = 'all' then
  begin
    BtnAll.Fill.Color := TAlphaColorRec.Orange;
    LblAll.TextSettings.FontColor := TAlphaColorRec.White;
    LblAll.TextSettings.Font.Style := [TFontStyle.fsBold];
  end
  else
  begin
    BtnAll.Fill.Color := TAlphaColorRec.White;
    LblAll.TextSettings.FontColor := TAlphaColorRec.Black;
    LblAll.TextSettings.Font.Style := [];
  end;
end;

procedure TMainForm.ListClick(Sender: TObject);
var
  Id: Integer;
  Task: TTaskItem;
  Err: string;
  Ok: Boolean;
  Detail: TTaskDetailForm;
  Idx: Integer;
  Work: TProc;
  Ui: TThreadProcedure;
begin
  if TaskList.Selected = nil then
    Exit;
  Idx := TaskList.Selected.Index;
  if (Idx < 0) or (Idx >= FIds.Count) then
    Exit;
  Id := FIds[Idx];

  SetBusy(True);

  Ui := procedure
    begin
      SetBusy(False);
      if not Ok then
      begin
        ShowError(Err);
        Exit;
      end;
      // Модальную форму создаём без владельца и уничтожаем сами,
      // после того как она закрылась. Освобождение внутри колбэка
      // ShowModal приводит к «Invalid pointer operation».
      Detail := TTaskDetailForm.Create(nil);
      try
        Detail.SetTask(Task);
        Detail.ShowModal;
      finally
        Detail.Free;
      end;
    end;

  Work := procedure
    begin
      Ok := FDM.LoadTask(Id, Task, Err);
      TThread.Queue(nil, Ui);
    end;

  TTask.Run(Work);
end;

{ ---------- Служебные ---------- }

procedure TMainForm.SetBusy(const ABusy: Boolean);
begin
  BtnLogin.Enabled := not ABusy;
  BtnRefresh.Enabled := not ABusy;
  BtnExit.Enabled := not ABusy;
  Busy.Enabled := ABusy;
  Busy.Visible := ABusy;
end;

procedure TMainForm.ShowError(const AMsg: string);
begin
  StatusLabel.Text := AMsg;
  StatusLabel.TextSettings.FontColor := TAlphaColorRec.Crimson;
  StatusLabel.Visible := True;
end;

procedure TMainForm.ShowLogin;
begin
  LoginPanel.Visible := True;
  LoginPanel.BringToFront;
end;

procedure TMainForm.HideLogin;
begin
  LoginPanel.Visible := False;
end;

{ ==================== ВРЕМЕННАЯ ДИАГНОСТИКА (удалить после отладки) ==================== }

procedure TMainForm.DiagLog(const AMsg: string);
var
  Path: string;
begin
  try
    Path := System.IOUtils.TPath.Combine(
      System.IOUtils.TPath.GetDocumentsPath, 'taskmobile_diag.txt');
    TFile.AppendAllText(Path,
      FormatDateTime('hh:nn:ss.zzz', Now) + '  ' + AMsg + sLineBreak);
    // дублируем рядом с exe - так файл проще найти
    try
      Path := System.IOUtils.TPath.Combine(
        System.SysUtils.ExtractFilePath(ParamStr(0)), 'taskmobile_diag.txt');
      TFile.AppendAllText(Path,
        FormatDateTime('hh:nn:ss.zzz', Now) + '  ' + AMsg + sLineBreak);
    except
    end;
  except
    // диагностика не должна влиять на приложение
  end;
end;

function TMainForm.DiagHitName(const AX, AY: Single): string;
var
  Obj: IControl;
  Intf: IControl;
  I: Integer;
begin
  Result := 'nil';
  Obj := ObjectAtPoint(ClientToScreen(PointF(AX, AY)));
  if Obj = nil then
    Exit;
  for I := 0 to ChildrenCount - 1 do
    if Supports(Children[I], IControl, Intf) and (Intf = Obj) then
      Exit(Children[I].ClassName + '#' + IntToStr(I));
  Result := 'other';
end;

function TMainForm.DiagProbe: string;
var
  Md: IFMXMultiDisplayService;
  D: TDisplay;
  I: Integer;
begin
  Result := 'disp=?';
  try
    if TPlatformServices.Current.SupportsPlatformService(IFMXMultiDisplayService, Md) then
    begin
      Result := 'disp=' + IntToStr(Md.DisplayCount) + ' desk=' +
        Format('%.0fx%.0f', [Double(Md.GetDesktopRect.Width), Double(Md.GetDesktopRect.Height)]);
      for I := 0 to Md.DisplayCount - 1 do
      begin
        D := Md.GetDisplay(I);
        Result := Result + ' d' + IntToStr(I) + '=' +
          Format('%.0fx%.0f@%.0f,%.0f', [Double(D.Bounds.Width), Double(D.Bounds.Height),
            Double(D.Bounds.Left), Double(D.Bounds.Top)]);
      end;
    end
    else
      Result := 'disp=NOTSUP';
  except
    Result := 'disp=ERR';
  end;
  {$IF Declared(FMXScreenWinPatchVersion)}
  Result := Result + ' patch=' + IntToStr(FMXScreenWinPatchVersion);
  {$ELSE}
  Result := Result + ' patch=ABSENT';
  {$ENDIF}
end;

function TMainForm.DiagDump: string;
var
  Lines: TStringList;
  I: Integer;
  Intf: IControl;
  Md: IFMXMultiDisplayService;
  Scr: IFMXScreenService;
  D: TDisplay;

  function Dbl(const V: Single): Double;
  begin
    Result := V;
  end;

  procedure Add(const S: string);
  begin
    Lines.Add(S);
  end;

  procedure AddF(const Fmt: string; const Args: array of const);
  begin
    try
      Add(Format(Fmt, Args));
    except
      { Format не должен рушить дамп }
    end;
  end;

  function Hit(const ARect: TRectF): string;
  begin
    try
      Result := DiagHitName(ARect.Left + (ARect.Right - ARect.Left) / 2,
        ARect.Top + (ARect.Bottom - ARect.Top) / 2);
    except
      Result := 'err';
    end;
  end;

begin
  Lines := TStringList.Create;
  try
    Add('=== DIAG ' + FormatDateTime('hh:nn:ss.zzz', Now) + ' ===');

    { --- мультимониторность (RSS-4146) --- }
    try
      if TPlatformServices.Current.SupportsPlatformService(IFMXMultiDisplayService, Md) then
      begin
        Add('multidisp count=' + IntToStr(Md.DisplayCount));
        AddF('desktop=(%.0f,%.0f)-(%.0f,%.0f)',
          [Dbl(Md.GetDesktopRect.Left), Dbl(Md.GetDesktopRect.Top),
           Dbl(Md.GetDesktopRect.Right), Dbl(Md.GetDesktopRect.Bottom)]);
        AddF('work=(%.0f,%.0f)-(%.0f,%.0f)',
          [Dbl(Md.GetWorkAreaRect.Left), Dbl(Md.GetWorkAreaRect.Top),
           Dbl(Md.GetWorkAreaRect.Right), Dbl(Md.GetWorkAreaRect.Bottom)]);
        for I := 0 to Md.DisplayCount - 1 do
        begin
          D := Md.GetDisplay(I);
          AddF('  disp[%d] idx=%d prim=%d scale=%.3f phys=(%d,%d)-(%d,%d) bounds=(%.0f,%.0f)-(%.0f,%.0f)',
            [I, D.Index, Ord(D.Primary), Dbl(D.Scale),
             D.PhysicalBounds.Left, D.PhysicalBounds.Top,
             D.PhysicalBounds.Right, D.PhysicalBounds.Bottom,
             Dbl(D.Bounds.Left), Dbl(D.Bounds.Top),
             Dbl(D.Bounds.Right), Dbl(D.Bounds.Bottom)]);
        end;
      end
      else
        Add('multidisp: NOT SUPPORTED');
    except
    end;
    try
      if TPlatformServices.Current.SupportsPlatformService(IFMXScreenService, Scr) then
        AddF('screensize=(%.0f,%.0f) screenscale=%.3f',
          [Dbl(Scr.GetScreenSize.X), Dbl(Scr.GetScreenSize.Y), Dbl(Scr.GetScreenScale)])
      else
        Add('screenservice: NOT SUPPORTED');
    except
    end;

    try
      AddF('form W=%.0f H=%.0f L=%.0f T=%.0f',
        [Dbl(Width), Dbl(Height), Dbl(Left), Dbl(Top)]);
      AddF('scale(by rect)=%.3f', [Dbl(LoginPanel.AbsoluteRect.Width / LoginPanel.Width)]);
    except
    end;
    try
      Add('ChildrenCount=' + IntToStr(ChildrenCount));
      for I := 0 to ChildrenCount - 1 do
      begin
        if Supports(Children[I], IControl, Intf) then
          AddF('[%d] %s IControl=1 GetVisible=%d',
            [I, Children[I].ClassName, Ord(Intf.GetVisible)])
        else
          AddF('[%d] %s IControl=0', [I, Children[I].ClassName]);
      end;
    except
    end;
    try
      AddF('LoginPanel abs=(%.0f,%.0f)-(%.0f,%.0f) vis=%d en=%d',
        [Dbl(LoginPanel.AbsoluteRect.Left), Dbl(LoginPanel.AbsoluteRect.Top),
         Dbl(LoginPanel.AbsoluteRect.Right), Dbl(LoginPanel.AbsoluteRect.Bottom),
         Ord(LoginPanel.Visible), Ord(LoginPanel.Enabled)]);
    except
    end;
    try
      AddF('TaskList abs=(%.0f,%.0f)-(%.0f,%.0f) vis=%d en=%d focused=%d',
        [Dbl(TaskList.AbsoluteRect.Left), Dbl(TaskList.AbsoluteRect.Top),
         Dbl(TaskList.AbsoluteRect.Right), Dbl(TaskList.AbsoluteRect.Bottom),
         Ord(TaskList.Visible), Ord(TaskList.Enabled), Ord(TaskList.IsFocused)]);
    except
    end;
    try
      AddF('EditLogin abs=(%.0f,%.0f)-(%.0f,%.0f) vis=%d en=%d canfocus=%d ro=%d tab=%d focused=%d',
        [Dbl(EditLogin.AbsoluteRect.Left), Dbl(EditLogin.AbsoluteRect.Top),
         Dbl(EditLogin.AbsoluteRect.Right), Dbl(EditLogin.AbsoluteRect.Bottom),
         Ord(EditLogin.Visible), Ord(EditLogin.Enabled), Ord(EditLogin.CanFocus),
         Ord(EditLogin.ReadOnly), Integer(EditLogin.TabOrder), Ord(EditLogin.IsFocused)]);
    except
    end;
    try
      AddF('EditPassword vis=%d en=%d tab=%d',
        [Ord(EditPassword.Visible), Ord(EditPassword.Enabled),
         Integer(EditPassword.TabOrder)]);
    except
    end;
    try
      AddF('BtnLogin abs=(%.0f,%.0f)-(%.0f,%.0f) en=%d tab=%d',
        [Dbl(BtnLogin.AbsoluteRect.Left), Dbl(BtnLogin.AbsoluteRect.Top),
         Dbl(BtnLogin.AbsoluteRect.Right), Dbl(BtnLogin.AbsoluteRect.Bottom),
         Ord(BtnLogin.Enabled), Integer(BtnLogin.TabOrder)]);
    except
    end;

    Add('hit HeaderRect   = ' + Hit(HeaderRect.AbsoluteRect));
    Add('hit BtnRefresh   = ' + Hit(BtnRefresh.AbsoluteRect));
    Add('hit BtnActive    = ' + Hit(BtnActive.AbsoluteRect));
    Add('hit TaskList     = ' + Hit(TaskList.AbsoluteRect));
    Add('hit EditLogin    = ' + Hit(EditLogin.AbsoluteRect));
    Add('hit EditPassword = ' + Hit(EditPassword.AbsoluteRect));
    Add('hit BtnLogin     = ' + Hit(BtnLogin.AbsoluteRect));
    Add('hit LoginPanel   = ' + Hit(LoginPanel.AbsoluteRect));
    Add('hit formCenter   = ' + DiagHitName(Width / 2, Height / 2));

    Add('=== END DIAG ===');
    Result := Lines.Text;
  finally
    Lines.Free;
  end;
end;

procedure TMainForm.ScheduleDiagDump;
var
  Work: TProc;
  Ui: TThreadProcedure;
begin
  Ui := procedure
    begin
      try
        ShowMessage(Copy(DiagDump, 1, 1500));
      except
      end;
    end;
  Work := procedure
    begin
      System.SysUtils.Sleep(1500);
      TThread.Queue(nil, Ui);
    end;
  TTask.Run(Work);
end;

procedure TMainForm.FormMouseDownDiag(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Single);
begin
  DiagLog(Format('FORM-MD button=%d x=%.0f y=%.0f', [Ord(Button), X, Y]));
end;

end.
