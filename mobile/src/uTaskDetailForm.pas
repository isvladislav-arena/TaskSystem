unit uTaskDetailForm;

interface

uses
  System.SysUtils, System.Types, System.UITypes, System.Classes, System.StrUtils,
  FMX.Types, FMX.Controls, FMX.Forms, FMX.Graphics, FMX.StdCtrls, FMX.Objects,
  FMX.Layouts, FMX.ScrollBox,
  uModels;

type
  TTaskDetailForm = class(TForm)
  published
    { Компоненты и обработчик из uTaskDetailForm.fmx — только published:
      иначе ридер не свяжет их с формой (nil → Access Violation). }

    HeaderRect: TRectangle;
    LogoLabel: TLabel;
    DividerRect: TRectangle;
    FBarTitle: TLabel;
    BtnClose: TRectangle;
    LblClose: TLabel;
    Box: TScrollBox;
    Content: TLayout;
    CardMain: TRectangle;
    CardProgress: TRectangle;
    CardEmployees: TRectangle;
    CardDescription: TRectangle;
    FTitle: TLabel;
    FProject: TLabel;
    FPriority: TLabel;
    FProgress: TProgressBar;
    FProgressText: TLabel;
    FCreated: TLabel;
    FPlan: TLabel;
    FFact: TLabel;
    FEmployees: TLabel;
    FDescription: TLabel;

    { Обработчики }
    procedure FormCreate(Sender: TObject);
  private
    FTask: TTaskItem;
    procedure DoCloseForm(Sender: TObject);
  public
    constructor Create(AOwner: TComponent); override;
    procedure SetTask(const ATask: TTaskItem);
  end;

implementation

{$R *.fmx}

constructor TTaskDetailForm.Create(AOwner: TComponent);
begin
  inherited;
end;

procedure TTaskDetailForm.FormCreate(Sender: TObject);
begin
  BtnClose.OnClick := DoCloseForm;
end;

procedure TTaskDetailForm.SetTask(const ATask: TTaskItem);
begin
  FTask := ATask;
  Caption := 'Задача #' + ATask.Id.ToString;
  FBarTitle.Text := ATask.Name;
  FTitle.Text := ATask.Name;
  FProject.Text := 'Проект: ' + IfThen(ATask.ProjectName <> '', ATask.ProjectName, '—');
  FPriority.Text := 'Приоритет: ' + PriorityLabel(ATask.Priority);
  FPriority.TextSettings.FontColor := PriorityColor(ATask.Priority);
  FProgress.Max := 100;
  FProgress.Value := ATask.Progress;
  FProgressText.Text := 'Выполнение: ' + IntToStr(ATask.Progress) + '%' +
    IfThen(ATask.IsOverdue, '  ·  ПРОСРОЧЕНО', '');
  if ATask.IsOverdue then
    FProgressText.TextSettings.FontColor := TAlphaColorRec.Crimson
  else
    FProgressText.TextSettings.FontColor := TAlphaColorRec.Black;

  FCreated.Text := 'Дата постановки: ' + FormatDateRu(ATask.DateCreated);
  FPlan.Text := 'Дата окончания (план): ' + FormatDateRu(ATask.DeadlinePlan);
  FFact.Text := 'Дата окончания (факт): ' + FormatDateRu(ATask.DeadlineFact);
  FEmployees.Text := 'Ответственные: ' +
    IfThen(ATask.Employees <> '', ATask.Employees, 'не назначены');
  if ATask.Description <> '' then
    FDescription.Text := ATask.Description
  else
    FDescription.Text := 'Описание отсутствует.';
end;

procedure TTaskDetailForm.DoCloseForm(Sender: TObject);
begin
  // Завершаем модальный цикл (владелец формы освободит её после ShowModal).
  ModalResult := mrCancel;
end;

end.
