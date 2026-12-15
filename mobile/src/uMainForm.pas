unit uMainForm;

interface

uses
  System.SysUtils, System.Types, System.UITypes, System.Classes, System.Generics.Collections,
  System.Threading, System.IOUtils, System.StrUtils,
  FMX.Types, FMX.Controls, FMX.Forms, FMX.Graphics, FMX.StdCtrls,
  FMX.Edit, FMX.Layouts, FMX.ListView, FMX.ListView.Appearances,
  uModels, uDM, uTaskDetailForm;

type
  TMainForm = class(TForm)
  private
    FDM: TDM;
    FFilter: string;            // active | done | all
    FIds: TList<Integer>;       // id задач по индексам списка

    FToolBar: TToolBar;
    FTitleLabel: TLabel;
    FBtnRefresh: TButton;
    FBtnExit: TButton;

    FFilterPanel: TLayout;
    FUserNameLabel: TLabel;
    FBtnActive: TButton;
    FBtnDone: TButton;
    FBtnAll: TButton;

    FList: TListView;
    FStatusLabel: TLabel;

    FLoginPanel: TLayout;
    FEditLogin: TEdit;
    FEditPassword: TEdit;
    FBtnLogin: TButton;
    FBusy: TAniIndicator;
    FLoginErrorLabel: TLabel;

    procedure BuildUI;
    procedure DoLogin(Sender: TObject);
    procedure DoLogout(Sender: TObject);
    procedure DoRefresh(Sender: TObject);
    procedure FilterClick(Sender: TObject);
    procedure ListClick(Sender: TObject);
    procedure SetBusy(const ABusy: Boolean);
    procedure ShowError(const AMsg: string);
    procedure ShowLogin;
    procedure HideLogin;
    procedure SaveSession;
    procedure ClearSession;
    procedure LoadSession;
    function SessionPath: string;
    procedure ApplyFilterHighlight;
    procedure FillList(const ATasks: TArray<TTaskItem>);
    procedure RefreshTasks(Sender: TObject);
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
  Caption := 'Мои задачи';
  ClientWidth := 380;
  ClientHeight := 640;
  Fill.Color := TAlphaColorRec.White;

  FIds := TList<Integer>.Create;
  FDM := TDM.Create(Self);
  FFilter := 'active';

  BuildUI;
  LoadSession;
end;

destructor TMainForm.Destroy;
begin
  FIds.Free;
  FDM.Free;
  inherited;
end;

{ ---------- Построение интерфейса (весь UI создаётся кодом) ---------- }

procedure TMainForm.BuildUI;
var
  L: TLayout;
  LoginTitle: TLabel;
  LoginLbl, PassLbl: TLabel;
begin
  { Верхняя панель }
  FToolBar := TToolBar.Create(Self);
  FToolBar.Parent := Self;
  FToolBar.Align := TAlignLayout.Top;
  FToolBar.Height := 48;

  FTitleLabel := TLabel.Create(Self);
  FTitleLabel.Parent := FToolBar;
  FTitleLabel.Align := TAlignLayout.Client;
  FTitleLabel.Text := 'Мои задачи';
  FTitleLabel.TextSettings.Font.Size := 16;
  FTitleLabel.TextSettings.Font.Style := [TFontStyle.fsBold];
  FTitleLabel.TextSettings.HorzAlign := TTextAlign.Leading;
  FTitleLabel.StyledSettings := [];

  FBtnRefresh := TButton.Create(Self);
  FBtnRefresh.Parent := FToolBar;
  FBtnRefresh.Align := TAlignLayout.Right;
  FBtnRefresh.Width := 86;
  FBtnRefresh.Text := 'Обновить';
  FBtnRefresh.OnClick := DoRefresh;

  FBtnExit := TButton.Create(Self);
  FBtnExit.Parent := FToolBar;
  FBtnExit.Align := TAlignLayout.Right;
  FBtnExit.Width := 72;
  FBtnExit.Text := 'Выйти';
  FBtnExit.OnClick := DoLogout;

  { Панель фильтра и имени пользователя }
  FFilterPanel := TLayout.Create(Self);
  FFilterPanel.Parent := Self;
  FFilterPanel.Align := TAlignLayout.Top;
  FFilterPanel.Height := 88;
  FFilterPanel.Padding.Rect := Rect(12, 6, 12, 6);

  FUserNameLabel := TLabel.Create(Self);
  FUserNameLabel.Parent := FFilterPanel;
  FUserNameLabel.Align := TAlignLayout.Top;
  FUserNameLabel.Height := 30;
  FUserNameLabel.Text := '';
  FUserNameLabel.TextSettings.Font.Size := 13;
  FUserNameLabel.TextSettings.FontColor := TAlphaColorRec.Dimgray;
  FUserNameLabel.StyledSettings := [];

  L := TLayout.Create(Self);
  L.Parent := FFilterPanel;
  L.Align := TAlignLayout.Top;
  L.Height := 44;
  L.Padding.Rect := Rect(0, 2, 0, 2);

  FBtnActive := TButton.Create(Self);
  FBtnActive.Parent := L;
  FBtnActive.Align := TAlignLayout.Left;
  FBtnActive.Width := 112;
  FBtnActive.Text := 'Активные';
  FBtnActive.OnClick := FilterClick;

  FBtnDone := TButton.Create(Self);
  FBtnDone.Parent := L;
  FBtnDone.Align := TAlignLayout.Left;
  FBtnDone.Width := 112;
  FBtnDone.Text := 'Выполненные';
  FBtnDone.OnClick := FilterClick;

  FBtnAll := TButton.Create(Self);
  FBtnAll.Parent := L;
  FBtnAll.Align := TAlignLayout.Left;
  FBtnAll.Width := 84;
  FBtnAll.Text := 'Все';
  FBtnAll.OnClick := FilterClick;

  { Список задач }
  FList := TListView.Create(Self);
  FList.Parent := Self;
  FList.Align := TAlignLayout.Client;
  FList.OnClick := ListClick;

  FStatusLabel := TLabel.Create(Self);
  FStatusLabel.Parent := Self;
  FStatusLabel.Align := TAlignLayout.Bottom;
  FStatusLabel.Height := 30;
  FStatusLabel.Text := '';
  FStatusLabel.TextSettings.HorzAlign := TTextAlign.Center;
  FStatusLabel.StyledSettings := [];
  FStatusLabel.Visible := False;

  { Панель входа (по центру, поверх списка) }
  FLoginPanel := TLayout.Create(Self);
  FLoginPanel.Parent := Self;
  FLoginPanel.Align := TAlignLayout.Center;
  FLoginPanel.Width := 340;
  FLoginPanel.Height := 320;
  FLoginPanel.Padding.Rect := Rect(18, 18, 18, 18);

  LoginTitle := TLabel.Create(Self);
  LoginTitle.Parent := FLoginPanel;
  LoginTitle.Align := TAlignLayout.Top;
  LoginTitle.Height := 30;
  LoginTitle.Text := 'Вход в систему';
  LoginTitle.TextSettings.Font.Size := 17;
  LoginTitle.TextSettings.Font.Style := [TFontStyle.fsBold];
  LoginTitle.TextSettings.HorzAlign := TTextAlign.Center;
  LoginTitle.StyledSettings := [];

  LoginLbl := TLabel.Create(Self);
  LoginLbl.Parent := FLoginPanel;
  LoginLbl.Align := TAlignLayout.Top;
  LoginLbl.Height := 20;
  LoginLbl.Text := 'Логин';
  LoginLbl.TextSettings.Font.Size := 12;
  LoginLbl.TextSettings.FontColor := TAlphaColorRec.Dimgray;
  LoginLbl.StyledSettings := [];

  FEditLogin := TEdit.Create(Self);
  FEditLogin.Parent := FLoginPanel;
  FEditLogin.Align := TAlignLayout.Top;
  FEditLogin.Height := 38;
  FEditLogin.Margins.Top := 4;

  PassLbl := TLabel.Create(Self);
  PassLbl.Parent := FLoginPanel;
  PassLbl.Align := TAlignLayout.Top;
  PassLbl.Height := 20;
  PassLbl.Text := 'Пароль';
  PassLbl.TextSettings.Font.Size := 12;
  PassLbl.TextSettings.FontColor := TAlphaColorRec.Dimgray;
  PassLbl.StyledSettings := [];

  FEditPassword := TEdit.Create(Self);
  FEditPassword.Parent := FLoginPanel;
  FEditPassword.Align := TAlignLayout.Top;
  FEditPassword.Height := 38;
  FEditPassword.Margins.Top := 4;
  FEditPassword.Password := True;

  FBtnLogin := TButton.Create(Self);
  FBtnLogin.Parent := FLoginPanel;
  FBtnLogin.Align := TAlignLayout.Top;
  FBtnLogin.Height := 46;
  FBtnLogin.Margins.Top := 14;
  FBtnLogin.Text := 'Войти';
  FBtnLogin.OnClick := DoLogin;

  FLoginErrorLabel := TLabel.Create(Self);
  FLoginErrorLabel.Parent := FLoginPanel;
  FLoginErrorLabel.Align := TAlignLayout.Top;
  FLoginErrorLabel.Height := 30;
  FLoginErrorLabel.Text := '';
  FLoginErrorLabel.TextSettings.Font.Size := 12;
  FLoginErrorLabel.TextSettings.FontColor := TAlphaColorRec.Crimson;
  FLoginErrorLabel.TextSettings.HorzAlign := TTextAlign.Center;
  FLoginErrorLabel.TextSettings.WordWrap := True;
  FLoginErrorLabel.StyledSettings := [];

  FBusy := TAniIndicator.Create(Self);
  FBusy.Parent := FLoginPanel;
  FBusy.Align := TAlignLayout.Center;
  FBusy.Width := 40;
  FBusy.Height := 40;
  FBusy.Enabled := False;
  FBusy.Visible := False;

  ApplyFilterHighlight;
end;

{ ---------- Сессия ---------- }

function TMainForm.SessionPath: string;
begin
  Result := TPath.Combine(TPath.GetDocumentsPath, 'taskmobile_session.txt');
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
      HideLogin;
      RefreshTasks(nil);
      Exit;
    except
    end;
  end;
  ShowLogin;
end;

{ ---------- Вход / выход ---------- }

procedure TMainForm.DoLogin(Sender: TObject);
var
  Login, Password, Err: string;
  Ok: Boolean;
begin
  Login := FEditLogin.Text.Trim;
  Password := FEditPassword.Text;
  if (Login = '') or (Password = '') then
  begin
    FLoginErrorLabel.Text := 'Введите логин и пароль.';
    Exit;
  end;

  FLoginErrorLabel.Text := '';
  SetBusy(True);
  TTask.Run(procedure
    begin
      Ok := FDM.Login(Login, Password, Err);
      TThread.Queue(nil, procedure
        begin
          SetBusy(False);
          if Ok then
          begin
            SaveSession;
            FUserNameLabel.Text := FDM.Employee.FullName +
              ' · ' + FDM.Employee.Position;
            HideLogin;
            RefreshTasks(nil);
          end
          else
            FLoginErrorLabel.Text := Err;
        end);
    end);
end;

procedure TMainForm.DoLogout(Sender: TObject);
var
  Err: string;
begin
  SetBusy(True);
  TTask.Run(procedure
    begin
      FDM.Logout(Err);
      TThread.Queue(nil, procedure
        begin
          SetBusy(False);
          ClearSession;
          FList.Items.Clear;
          FUserNameLabel.Text := '';
          ShowLogin;
        end);
    end);
end;

{ ---------- Список задач ---------- }

procedure TMainForm.FillList(const ATasks: TArray<TTaskItem>);
var
  I: Integer;
  Item: TListViewItem;
begin
  FList.Items.Clear;
  FIds.Clear;
  for I := 0 to Length(ATasks) - 1 do
  begin
    Item := FList.Items.Add;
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
begin
  SetBusy(True);
  TTask.Run(procedure
    begin
      Ok := FDM.LoadTasks(FFilter, Tasks, Err);
      TThread.Queue(nil, procedure
        begin
          SetBusy(False);
          if not Ok then
          begin
            if Err.Contains('токен') then
            begin
              ClearSession;
              ShowLogin;
              FLoginErrorLabel.Text := 'Сессия истекла. Войдите снова.';
            end
            else
              ShowError(Err);
            Exit;
          end;
          FillList(Tasks);
          if Length(Tasks) = 0 then
            ShowError('Задачи не найдены.')
          else
            FStatusLabel.Visible := False;
        end);
    end);
end;

procedure TMainForm.FilterClick(Sender: TObject);
begin
  if Sender = FBtnActive then
    FFilter := 'active'
  else if Sender = FBtnDone then
    FFilter := 'done'
  else
    FFilter := 'all';
  ApplyFilterHighlight;
  RefreshTasks(nil);
end;

procedure TMainForm.ApplyFilterHighlight;
begin
  if FFilter = 'active' then
    FBtnActive.TextSettings.Font.Style := [TFontStyle.fsBold]
  else
    FBtnActive.TextSettings.Font.Style := [];
  if FFilter = 'done' then
    FBtnDone.TextSettings.Font.Style := [TFontStyle.fsBold]
  else
    FBtnDone.TextSettings.Font.Style := [];
  if FFilter = 'all' then
    FBtnAll.TextSettings.Font.Style := [TFontStyle.fsBold]
  else
    FBtnAll.TextSettings.Font.Style := [];
end;

procedure TMainForm.ListClick(Sender: TObject);
var
  Id: Integer;
  Task: TTaskItem;
  Err: string;
  Ok: Boolean;
  Detail: TTaskDetailForm;
  Idx: Integer;
begin
  if FList.Selected = nil then
    Exit;
  Idx := FList.Selected.Index;
  if (Idx < 0) or (Idx >= FIds.Count) then
    Exit;
  Id := FIds[Idx];

  SetBusy(True);
  TTask.Run(procedure
    begin
      Ok := FDM.LoadTask(Id, Task, Err);
      TThread.Queue(nil, procedure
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
        end);
    end);
end;

{ ---------- Служебные ---------- }

procedure TMainForm.SetBusy(const ABusy: Boolean);
begin
  FBtnLogin.Enabled := not ABusy;
  FBtnRefresh.Enabled := not ABusy;
  FBtnExit.Enabled := not ABusy;
  FBusy.Enabled := ABusy;
  FBusy.Visible := ABusy;
end;

procedure TMainForm.ShowError(const AMsg: string);
begin
  FStatusLabel.Text := AMsg;
  FStatusLabel.TextSettings.FontColor := TAlphaColorRec.Crimson;
  FStatusLabel.Visible := True;
end;

procedure TMainForm.ShowLogin;
begin
  FLoginPanel.Visible := True;
  FLoginPanel.BringToFront;
end;

procedure TMainForm.HideLogin;
begin
  FLoginPanel.Visible := False;
end;

end.
