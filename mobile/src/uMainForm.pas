unit uMainForm;

interface

uses
  System.SysUtils, System.Types, System.UITypes, System.Classes, System.Generics.Collections,
  System.Threading, System.StrUtils,
  FMX.Types, FMX.Controls, FMX.Forms, FMX.Graphics, FMX.StdCtrls, FMX.Objects,
  FMX.Edit, FMX.Layouts, FMX.ListView, FMX.ListView.Appearances,
  FMX.Platform, FMX.FontManager, FMX.Dialogs,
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
  ScreenService: IFMXScreenService;
  Sz: TPointF;
  L, T: Single;
begin
  if TPlatformServices.Current.SupportsPlatformService(
    IFMXScreenService, ScreenService) then
    Sz := ScreenService.GetScreenSize
  else
  begin
    Sz.X := 1024;
    Sz.Y := 768;
  end;
  L := (Sz.X - Width) / 2;
  T := (Sz.Y - Height) / 2;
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

function TMainForm.DiagDump: string;
var
  Lines: TStringList;
  I: Integer;
  Intf: IControl;
  Md: IFMXMultiDisplayService;
  Scr: IFMXScreenService;
  D: TDisplay;

  function Hit(const ARect: TRectF): string;
  begin
    Result := DiagHitName(ARect.Left + (ARect.Right - ARect.Left) / 2,
      ARect.Top + (ARect.Bottom - ARect.Top) / 2);
  end;

begin
  Lines := TStringList.Create;
  try
    Lines.Add('=== DIAG ' + FormatDateTime('hh:nn:ss.zzz', Now) + ' ===');

    { --- диагностика мультимониторности (RSS-4146) --- }
    if TPlatformServices.Current.SupportsPlatformService(IFMXMultiDisplayService, Md) then
    begin
      Lines.Add(Format('multidisp count=%d desktop=(%.0f,%.0f)-(%.0f,%.0f) work=(%.0f,%.0f)-(%.0f,%.0f)',
        [Md.DisplayCount, Md.GetDesktopRect.Left, Md.GetDesktopRect.Top,
         Md.GetDesktopRect.Right, Md.GetDesktopRect.Bottom,
         Md.GetWorkAreaRect.Left, Md.GetWorkAreaRect.Top,
         Md.GetWorkAreaRect.Right, Md.GetWorkAreaRect.Bottom]));
      for I := 0 to Md.DisplayCount - 1 do
      begin
        D := Md.GetDisplay(I);
        Lines.Add(Format('  disp[%d] idx=%d prim=%d scale=%.3f phys=(%d,%d)-(%d,%d) bounds=(%.0f,%.0f)-(%.0f,%.0f)',
          [I, D.Index, Ord(D.Primary), D.Scale,
           D.PhysicalBounds.Left, D.PhysicalBounds.Top, D.PhysicalBounds.Right, D.PhysicalBounds.Bottom,
           D.Bounds.Left, D.Bounds.Top, D.Bounds.Right, D.Bounds.Bottom]));
      end;
    end
    else
      Lines.Add('multidisp: NOT SUPPORTED');
    if TPlatformServices.Current.SupportsPlatformService(IFMXScreenService, Scr) then
      Lines.Add(Format('screensize=(%.0f,%.0f) screenscale=%.3f',
        [Scr.GetScreenSize.X, Scr.GetScreenSize.Y, Scr.GetScreenScale]))
    else
      Lines.Add('screenservice: NOT SUPPORTED');
    Lines.Add(Format('form W=%.0f H=%.0f L=%.0f T=%.0f',
      [Width, Height, Left, Top]));
    Lines.Add(Format('scale(by rect)=%.3f',
      [LoginPanel.AbsoluteRect.Width / LoginPanel.Width]));
    Lines.Add('ChildrenCount=' + IntToStr(ChildrenCount));
    for I := 0 to ChildrenCount - 1 do
    begin
      if Supports(Children[I], IControl, Intf) then
        Lines.Add(Format('[%d] %s IControl=1 GetVisible=%d', [I,
          Children[I].ClassName, Ord(Intf.GetVisible)]))
      else
        Lines.Add(Format('[%d] %s IControl=0', [I, Children[I].ClassName]));
    end;
    Lines.Add(Format('LoginPanel abs=(%.0f,%.0f)-(%.0f,%.0f) vis=%d en=%d',
      [LoginPanel.AbsoluteRect.Left, LoginPanel.AbsoluteRect.Top,
       LoginPanel.AbsoluteRect.Right, LoginPanel.AbsoluteRect.Bottom,
       Ord(LoginPanel.Visible), Ord(LoginPanel.Enabled)]));
    Lines.Add(Format('TaskList abs=(%.0f,%.0f)-(%.0f,%.0f) vis=%d en=%d focused=%d',
      [TaskList.AbsoluteRect.Left, TaskList.AbsoluteRect.Top,
       TaskList.AbsoluteRect.Right, TaskList.AbsoluteRect.Bottom,
       Ord(TaskList.Visible), Ord(TaskList.Enabled), Ord(TaskList.IsFocused)]));
    Lines.Add(Format('EditLogin abs=(%.0f,%.0f)-(%.0f,%.0f) vis=%d en=%d canfocus=%d ro=%d tab=%d focused=%d',
      [EditLogin.AbsoluteRect.Left, EditLogin.AbsoluteRect.Top,
       EditLogin.AbsoluteRect.Right, EditLogin.AbsoluteRect.Bottom,
       Ord(EditLogin.Visible), Ord(EditLogin.Enabled), Ord(EditLogin.CanFocus),
       Ord(EditLogin.ReadOnly), Integer(EditLogin.TabOrder), Ord(EditLogin.IsFocused)]));
    Lines.Add(Format('EditPassword vis=%d en=%d tab=%d',
      [Ord(EditPassword.Visible), Ord(EditPassword.Enabled),
       Integer(EditPassword.TabOrder)]));
    Lines.Add(Format('BtnLogin abs=(%.0f,%.0f)-(%.0f,%.0f) en=%d tab=%d',
      [BtnLogin.AbsoluteRect.Left, BtnLogin.AbsoluteRect.Top,
       BtnLogin.AbsoluteRect.Right, BtnLogin.AbsoluteRect.Bottom,
       Ord(BtnLogin.Enabled), Integer(BtnLogin.TabOrder)]));
    Lines.Add('hit HeaderRect   = ' + Hit(HeaderRect.AbsoluteRect));
    Lines.Add('hit BtnRefresh   = ' + Hit(BtnRefresh.AbsoluteRect));
    Lines.Add('hit BtnActive    = ' + Hit(BtnActive.AbsoluteRect));
    Lines.Add('hit TaskList     = ' + Hit(TaskList.AbsoluteRect));
    Lines.Add('hit EditLogin    = ' + Hit(EditLogin.AbsoluteRect));
    Lines.Add('hit EditPassword = ' + Hit(EditPassword.AbsoluteRect));
    Lines.Add('hit BtnLogin     = ' + Hit(BtnLogin.AbsoluteRect));
    Lines.Add('hit LoginPanel   = ' + Hit(LoginPanel.AbsoluteRect));
    Lines.Add('hit formCenter   = ' + DiagHitName(Width / 2, Height / 2));

    Lines.Add('=== END DIAG ===');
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
