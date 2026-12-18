program TaskMobile;

uses
  System.StartUpCopy,
  FMX.Forms,
  {$IFDEF MSWINDOWS}
  { Исправленная копия FMX.Platform.Screen.Win (обход RSS-4146). Именно здесь, а не
    только в .dproj: DCCReference — лишь метаданные IDE, а компилятор берёт юниты из
    uses .dpr. Без этой строки в exe попадает стандартный RTL-юнит, и мышь остаётся
    «мёртвой» на мониторах 2 и 3. }
  FMX.Platform.Screen.Win in 'src\FMX.Platform.Screen.Win.pas',
  {$ENDIF}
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
