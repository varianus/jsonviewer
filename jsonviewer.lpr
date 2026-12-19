program JsonViewer;

{$mode objfpc}{$H+}

uses
  {$IFDEF UNIX}
  cthreads,
  {$ENDIF}
  {$IFDEF HASAMIGA}
  athreads,
  {$ENDIF}
  Interfaces, // LCL widgetset
  Forms,
  {$IFDEF WINDOWS}
  uDarkStyleParams,
  uMetaDarkStyle,
  uDarkStyleSchemes,
  {$ENDIF}
  uSynJsonHighlighter,
  uMainForm,
  uJsonExporter;

{$R *.res}

begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;

  {$IFDEF WINDOWS}
  // Attiva il tema scuro MetaDarkStyle prima di inizializzare i form
  PreferredAppMode := pamAllowDark;
  uMetaDarkStyle.ApplyMetaDarkStyle(DefaultDark);
  {$ENDIF}

  Application.Initialize;
  Application.CreateForm(TfrmMain, frmMain);
  Application.Run;
end.
