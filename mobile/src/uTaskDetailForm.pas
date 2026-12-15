unit uTaskDetailForm;

interface

uses
  System.SysUtils, System.Types, System.UITypes, System.Classes, System.StrUtils,
  FMX.Types, FMX.Controls, FMX.Forms, FMX.Graphics, FMX.StdCtrls,
  FMX.Layouts, FMX.ScrollBox,
  uModels;

type
  TTaskDetailForm = class(TForm)
  private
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
    FBarTitle: TLabel;
    FTask: TTaskItem;
    procedure BuildUI;
    procedure DoCloseForm(Sender: TObject);
    function MakeLabel(const ACaption, AValue: string; ASize: Single;
      ABold: Boolean; AColor: TAlphaColor): TLabel;
  public
    constructor Create(AOwner: TComponent); override;
    procedure SetTask(const ATask: TTaskItem);
  end;

implementation

{$R *.fmx}

constructor TTaskDetailForm.Create(AOwner: TComponent);
begin
  inherited;
  Caption := 'Карточка задачи';
  ClientWidth := 380;
  ClientHeight := 600;
  Fill.Color := TAlphaColorRec.White;
  BuildUI;
end;

function TTaskDetailForm.MakeLabel(const ACaption, AValue: string;
  ASize: Single; ABold: Boolean; AColor: TAlphaColor): TLabel;
begin
  Result := TLabel.Create(Self);
  Result.Text := ACaption;
  if AValue <> '' then
    Result.Text := Result.Text + AValue;
  Result.TextSettings.Font.Size := ASize;
  if ABold then
    Result.TextSettings.Font.Style := [TFontStyle.fsBold];
  Result.TextSettings.FontColor := AColor;
  Result.TextSettings.WordWrap := True;
  Result.StyledSettings := [];
end;

procedure TTaskDetailForm.BuildUI;
var
  Bar: TToolBar;
  BtnClose: TButton;
  BarTitle: TLabel;
  Box: TScrollBox;
  L: TLayout;
  Sep: TLabel;
begin
  Bar := TToolBar.Create(Self);
  Bar.Parent := Self;
  Bar.Align := TAlignLayout.Top;
  Bar.Height := 48;

  BtnClose := TButton.Create(Self);
  BtnClose.Parent := Bar;
  BtnClose.Align := TAlignLayout.Left;
  BtnClose.Width := 80;
  BtnClose.Text := 'Закрыть';
  BtnClose.OnClick := DoCloseForm;

  BarTitle := TLabel.Create(Self);
  FBarTitle := BarTitle;
  BarTitle.Parent := Bar;
  BarTitle.Align := TAlignLayout.Client;
  BarTitle.Text := 'Задача';
  BarTitle.TextSettings.Font.Size := 16;
  BarTitle.TextSettings.Font.Style := [TFontStyle.fsBold];
  BarTitle.StyledSettings := [];

  Box := TScrollBox.Create(Self);
  Box.Parent := Self;
  Box.Align := TAlignLayout.Client;
  Box.Padding.Rect := Rect(16, 12, 16, 12);

  L := TLayout.Create(Self);
  L.Parent := Box;
  L.Align := TAlignLayout.Top;
  L.Height := 560; // высота подстроится по содержимому

  FTitle := MakeLabel('', '', 17, True, TAlphaColorRec.Black);
  FTitle.Parent := L;
  FTitle.Align := TAlignLayout.Top;
  FTitle.Height := 50;
  FTitle.Margins.Bottom := 6;

  FProject := MakeLabel('Проект: ', '', 13, False, TAlphaColorRec.Dimgray);
  FProject.Parent := L;
  FProject.Align := TAlignLayout.Top;
  FProject.Height := 24;

  Sep := MakeLabel('', '', 6, False, TAlphaColorRec.White);
  Sep.Parent := L;
  Sep.Align := TAlignLayout.Top;
  Sep.Height := 8;

  FPriority := MakeLabel('Приоритет: ', '', 14, True, TAlphaColorRec.Gray);
  FPriority.Parent := L;
  FPriority.Align := TAlignLayout.Top;
  FPriority.Height := 26;

  Sep := MakeLabel('', '', 6, False, TAlphaColorRec.White);
  Sep.Parent := L;
  Sep.Align := TAlignLayout.Top;
  Sep.Height := 8;

  FProgress := TProgressBar.Create(Self);
  FProgress.Parent := L;
  FProgress.Align := TAlignLayout.Top;
  FProgress.Height := 24;
  FProgress.Max := 100;
  FProgress.Value := 0;

  FProgressText := MakeLabel('', '', 14, True, TAlphaColorRec.Black);
  FProgressText.Parent := L;
  FProgressText.Align := TAlignLayout.Top;
  FProgressText.Height := 26;
  FProgressText.Margins.Top := 4;

  Sep := MakeLabel('', '', 6, False, TAlphaColorRec.White);
  Sep.Parent := L;
  Sep.Align := TAlignLayout.Top;
  Sep.Height := 10;

  FCreated := MakeLabel('Дата постановки: ', '', 13, False, TAlphaColorRec.Black);
  FCreated.Parent := L;
  FCreated.Align := TAlignLayout.Top;
  FCreated.Height := 24;

  FPlan := MakeLabel('Дата окончания (план): ', '', 13, False, TAlphaColorRec.Black);
  FPlan.Parent := L;
  FPlan.Align := TAlignLayout.Top;
  FPlan.Height := 24;

  FFact := MakeLabel('Дата окончания (факт): ', '', 13, False, TAlphaColorRec.Black);
  FFact.Parent := L;
  FFact.Align := TAlignLayout.Top;
  FFact.Height := 24;

  Sep := MakeLabel('', '', 6, False, TAlphaColorRec.White);
  Sep.Parent := L;
  Sep.Align := TAlignLayout.Top;
  Sep.Height := 10;

  FEmployees := MakeLabel('Ответственные: ', '', 13, False, TAlphaColorRec.Black);
  FEmployees.Parent := L;
  FEmployees.Align := TAlignLayout.Top;
  FEmployees.Height := 48;

  Sep := MakeLabel('', '', 6, False, TAlphaColorRec.White);
  Sep.Parent := L;
  Sep.Align := TAlignLayout.Top;
  Sep.Height := 10;

  FDescription := MakeLabel('', '', 13, False, TAlphaColorRec.Black);
  FDescription.Parent := L;
  FDescription.Align := TAlignLayout.Top;
  FDescription.Height := 200;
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
