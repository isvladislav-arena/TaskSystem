program TaskMobile;

uses
  System.StartUpCopy,
  FMX.Forms,
  uModels in 'src\uModels.pas',
  uDM in 'src\uDM.pas' {DM: TDataModule},
  uMainForm in 'src\uMainForm.pas' {MainForm: TForm},
  uTaskDetailForm in 'src\uTaskDetailForm.pas' {TaskDetailForm: TForm};

{$R *.res}

begin
  Application.Initialize;
  Application.CreateForm(TMainForm, MainForm);
  Application.Run;
end.
