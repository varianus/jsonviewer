unit uMainForm;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, Graphics, Dialogs, ComCtrls, ExtCtrls,
  StdCtrls, Grids, Menus, LCLType, fpjson, jsonparser,
  SynEdit, SynEditTypes,
  uSynJsonHighlighter, uJsonExporter;

type
  TJsonNodeMeta = class
  public
    KeyName: string;
    JsonPath: string;
    Data: TJSONData;
    NodeType: TJSONtype;
    DisplayValue: string;
    constructor Create(const AKeyName, APath: string; AData: TJSONData);
  end;

  { TfrmMain }

  TfrmMain = class(TForm)
    btnCollapseAll: TButton;
    btnExpandAll: TButton;
    btnExport: TButton;
    btnFindNext: TButton;
    btnFindPrev: TButton;
    btnFormatJson: TButton;
    btnMinifyJson: TButton;
    btnOpenFile: TButton;
    chkCaseSensitive: TCheckBox;
    dlgOpen: TOpenDialog;
    dlgSave: TSaveDialog;
    edtCodeSearch: TEdit;
    edtNodeName: TEdit;
    edtNodePath: TEdit;
    edtNodeSearch: TEdit;
    edtNodeType: TEdit;
    grdProperties: TStringGrid;
    lblCodeMatchInfo: TLabel;
    lblCodeSearch: TLabel;
    lblDetailTitle: TLabel;
    lblNodeMatchCount: TLabel;
    lblNodeNameCaption: TLabel;
    lblNodePathCaption: TLabel;
    lblNodeSearch: TLabel;
    lblNodeTypeCaption: TLabel;
    lblStatus: TLabel;
    memNodeValue: TMemo;
    pgcMain: TPageControl;
    pnlCodeSearch: TPanel;
    pnlDetailHeader: TPanel;
    pnlDetails: TPanel;
    pnlTopBar: TPanel;
    pnlTreeSearch: TPanel;
    sbStatus: TStatusBar;
    splViewer: TSplitter;
    synJson: TSynEdit;
    tsJsonCode: TTabSheet;
    tsTreeViewer: TTabSheet;
    tvJson: TTreeView;
    procedure btnCollapseAllClick(Sender: TObject);
    procedure btnExpandAllClick(Sender: TObject);
    procedure btnExportClick(Sender: TObject);
    procedure btnFindNextClick(Sender: TObject);
    procedure btnFindPrevClick(Sender: TObject);
    procedure btnFormatJsonClick(Sender: TObject);
    procedure btnMinifyJsonClick(Sender: TObject);
    procedure btnOpenFileClick(Sender: TObject);
    procedure edtCodeSearchChange(Sender: TObject);
    procedure edtCodeSearchKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure edtNodeSearchChange(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure pgcMainChange(Sender: TObject);
    procedure synJsonChange(Sender: TObject);
    procedure tvJsonChange(Sender: TObject; Node: TTreeNode);
    procedure tvJsonCustomDrawItem(Sender: TCustomTreeView; Node: TTreeNode;
      State: TCustomDrawState; var DefaultDraw: Boolean);
    procedure tvJsonMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure tvJsonMouseUp(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
  private
    FRootData: TJSONData;
    FSynHighlighter: TSynJsonHighlighter;
    FTreeDirty: Boolean;
    FTotalNodes: Integer;
    FLastSelectedPath: string;
    FRebuildingTree: Boolean;
    procedure ConfigureDarkSyntaxPalette;
    procedure LoadSampleJson;
    function ParseJsonFromEditor(out ErrMsg: string): Boolean;
    procedure RebuildTree(const FilterText: string);
    procedure ClearTreeNodes;
    function FindNodeByJsonPath(const APath: string): TTreeNode;
    function AddJsonNodeRecursive(ParentNode: TTreeNode; const KeyName, Path: string;
      Data: TJSONData; const FilterLower: string; out MatchCount: Integer): TTreeNode;
    procedure UpdateDetailsPanel(Meta: TJsonNodeMeta);
    procedure ExecuteCodeSearch(Backwards: Boolean);
    function JsonTypeToLabel(AType: TJSONtype): string;
  public
  end;

var
  frmMain: TfrmMain;

implementation

{$R *.lfm}

type
  TTreeViewAccess = class(TTreeView);

const
  // Colori BGR per TCanvas (Free Pascal LCL TColor usa 0x00BBGGRR)
  CLR_STRING_BLUE   = TColor($00F6823B); // #3B82F6
  CLR_NUMBER_GREEN  = TColor($005EC522); // #22C55E
  CLR_BOOL_ORANGE   = TColor($001673F9); // #F97316
  CLR_NULL_GRAY     = TColor($008A8A8A); // #8A8A8A
  CLR_ARRAY_TEXT    = TColor($00C8B638); // #38B6C8
  CLR_OBJECT_TEXT   = TColor($00FA9C60); // #609CFA
  CLR_MATCH_BG      = TColor($004B341E); // Evidenziazione nodo cercato

{ TJsonNodeMeta }

constructor TJsonNodeMeta.Create(const AKeyName, APath: string; AData: TJSONData);
begin
  inherited Create;
  KeyName := AKeyName;
  JsonPath := APath;
  Data := AData;
  if Assigned(AData) then
  begin
    NodeType := AData.JSONType;
    case NodeType of
      jtObject: DisplayValue := Format('{%d}', [TJSONObject(AData).Count]);
      jtArray:  DisplayValue := Format('[%d]', [TJSONArray(AData).Count]);
      jtString: DisplayValue := '"' + AData.AsString + '"';
      jtNumber: DisplayValue := AData.AsJSON;
      jtBoolean:
        if AData.AsBoolean then DisplayValue := 'true' else DisplayValue := 'false';
      jtNull:   DisplayValue := 'null';
    else
      DisplayValue := AData.AsJSON;
    end;
  end
  else
  begin
    NodeType := jtNull;
    DisplayValue := 'null';
  end;
end;

{ TfrmMain }

procedure TfrmMain.FormCreate(Sender: TObject);
begin
  FRootData := nil;
  FTreeDirty := True;
  FLastSelectedPath := '';
  FRebuildingTree := False;
  FSynHighlighter := TSynJsonHighlighter.Create(Self);
  synJson.Highlighter := FSynHighlighter;
  ConfigureDarkSyntaxPalette;

  grdProperties.Cells[0, 0] := 'Proprietà';
  grdProperties.Cells[1, 0] := 'Valore';
  grdProperties.Cells[2, 0] := 'Tipo';

  LoadSampleJson;
  pgcMain.ActivePage := tsJsonCode;
end;

procedure TfrmMain.FormDestroy(Sender: TObject);
begin
  ClearTreeNodes;
  FreeAndNil(FRootData);
end;

procedure TfrmMain.ConfigureDarkSyntaxPalette;
begin
  synJson.Color := $001E1E1E;
  synJson.Font.Color := $00E4E4E7;
  synJson.Gutter.Color := $00252526;
  synJson.LineHighlightColor.Background := $002D2D30;

  FSynHighlighter.KeyAttri.Foreground := $00F3B478;      // Blu chiaro chiavi
  FSynHighlighter.StringAttri.Foreground := $0078B6E6;   // Ambra/Pesca stringhe
  FSynHighlighter.NumberAttri.Foreground := $0081E075;   // Verde numeri
  FSynHighlighter.SymbolAttri.Foreground := $00D4D4D8;   // Parentesi e punteggiatura
  FSynHighlighter.IdentifierAttri.Foreground := $00569CD6; // true / false / null

  tvJson.Color := $001E1E1E;
  tvJson.Font.Name := 'JetBrains Mono';
  tvJson.Font.Size := 10;
  tvJson.Font.Color := $00E4E4E7;
  tvJson.Options := tvJson.Options +
    [tvoRowSelect, tvoShowButtons, tvoShowRoot, tvoReadOnly, tvoRightClickSelect] -
    [tvoThemedDraw, tvoShowLines];
end;

procedure TfrmMain.LoadSampleJson;
begin
  synJson.Text :=
    '{' + LineEnding +
    '  "applicazione": "Lazarus JSON Viewer",' + LineEnding +
    '  "versione": 2.4,' + LineEnding +
    '  "temaScuro": true,' + LineEnding +
    '  "autore": {' + LineEnding +
    '    "linguaggio": "Free Pascal",' + LineEnding +
    '    "ide": "Lazarus LCL",' + LineEnding +
    '    "package": ["MetaDarkStyle", "SynEdit", "fpjson"]' + LineEnding +
    '  },' + LineEnding +
    '  "funzionalita": [' + LineEnding +
    '    { "nome": "Evidenziazione sintassi", "attiva": true, "priorita": 1 },' + LineEnding +
    '    { "nome": "Ricerca nodi in tempo reale", "attiva": true, "priorita": 2 },' + LineEnding +
    '    { "nome": "Esportazione multi-formato", "attiva": true, "priorita": 3 }' + LineEnding +
    '  ]' + LineEnding +
    '}';
  FTreeDirty := True;
  synJsonChange(nil);
end;

function TfrmMain.ParseJsonFromEditor(out ErrMsg: string): Boolean;
var
  Parsed: TJSONData;
begin
  Result := False;
  ErrMsg := '';
  if Trim(synJson.Text) = '' then
  begin
    ErrMsg := 'Editor vuoto';
    Exit;
  end;

  try
    Parsed := GetJSON(synJson.Text, True);
    FreeAndNil(FRootData);
    FRootData := Parsed;
    Result := True;
  except
    on E: Exception do
      ErrMsg := E.Message;
  end;
end;

procedure TfrmMain.synJsonChange(Sender: TObject);
var
  ErrMsg: string;
begin
  FTreeDirty := True;
  if ParseJsonFromEditor(ErrMsg) then
  begin
    lblStatus.Caption := 'JSON valido';
    lblStatus.Font.Color := CLR_NUMBER_GREEN;
    sbStatus.Panels[0].Text := 'JSON valido';
  end
  else
  begin
    lblStatus.Caption := 'Errore: ' + ErrMsg;
    lblStatus.Font.Color := CLR_BOOL_ORANGE;
    sbStatus.Panels[0].Text := 'Errore sintassi JSON';
  end;
end;

procedure TfrmMain.pgcMainChange(Sender: TObject);
begin
  if (pgcMain.ActivePage = tsTreeViewer) and FTreeDirty then
    RebuildTree(edtNodeSearch.Text);
end;

procedure TfrmMain.ClearTreeNodes;
var
  I: Integer;
begin
  for I := 0 to tvJson.Items.Count - 1 do
    if Assigned(tvJson.Items[I].Data) then
    begin
      TObject(tvJson.Items[I].Data).Free;
      tvJson.Items[I].Data := nil;
    end;
  tvJson.Items.Clear;
end;

function TfrmMain.AddJsonNodeRecursive(ParentNode: TTreeNode; const KeyName, Path: string;
  Data: TJSONData; const FilterLower: string; out MatchCount: Integer): TTreeNode;
var
  I, ChildMatches: Integer;
  Obj: TJSONObject;
  Arr: TJSONArray;
  ChildNode, FirstChild: TTreeNode;
  Meta: TJsonNodeMeta;
  SelfMatches: Boolean;
  ChildPath: string;
begin
  MatchCount := 0;
  Result := nil;
  Meta := TJsonNodeMeta.Create(KeyName, Path, Data);

  SelfMatches := (FilterLower = '') or
    (Pos(FilterLower, LowerCase(KeyName)) > 0) or
    (Pos(FilterLower, LowerCase(Meta.DisplayValue)) > 0);

  if Data.JSONType in [jtObject, jtArray] then
  begin
    Result := tvJson.Items.AddChildObject(ParentNode, KeyName + ' : ' + Meta.DisplayValue, Meta);
    Inc(FTotalNodes);

    if Data.JSONType = jtObject then
    begin
      Obj := TJSONObject(Data);
      for I := 0 to Obj.Count - 1 do
      begin
        ChildPath := Path + '.' + Obj.Names[I];
        ChildNode := AddJsonNodeRecursive(Result, Obj.Names[I], ChildPath,
          Obj.Items[I], FilterLower, ChildMatches);
        Inc(MatchCount, ChildMatches);
      end;
    end
    else
    begin
      Arr := TJSONArray(Data);
      for I := 0 to Arr.Count - 1 do
      begin
        ChildPath := Format('%s[%d]', [Path, I]);
        ChildNode := AddJsonNodeRecursive(Result, Format('[%d]', [I]), ChildPath,
          Arr.Items[I], FilterLower, ChildMatches);
        Inc(MatchCount, ChildMatches);
      end;
    end;

    if SelfMatches then Inc(MatchCount);

    // Se il filtro è attivo e né il nodo né i figli corrispondono, rimuovilo
    if (FilterLower <> '') and (MatchCount = 0) then
    begin
      FirstChild := Result;
      FreeAndNil(Meta);
      FirstChild.Data := nil;
      FirstChild.Delete;
      Result := nil;
    end;
  end
  else
  begin
    if SelfMatches then
    begin
      Result := tvJson.Items.AddChildObject(ParentNode, KeyName + ' : ' + Meta.DisplayValue, Meta);
      Inc(FTotalNodes);
      Inc(MatchCount);
    end
    else
      Meta.Free;
  end;
end;

function TfrmMain.FindNodeByJsonPath(const APath: string): TTreeNode;
var
  I: Integer;
  Node: TTreeNode;
begin
  Result := nil;
  if APath = '' then Exit;
  for I := 0 to tvJson.Items.Count - 1 do
  begin
    Node := tvJson.Items[I];
    if Assigned(Node.Data) and (TJsonNodeMeta(Node.Data).JsonPath = APath) then
    begin
      Result := Node;
      Exit;
    end;
  end;
end;

procedure TfrmMain.RebuildTree(const FilterText: string);
var
  ErrMsg, SavedPath: string;
  Matches: Integer;
  RootNode, TargetNode, ParentNode: TTreeNode;
begin
  if not ParseJsonFromEditor(ErrMsg) then
  begin
    ClearTreeNodes;
    lblNodeMatchCount.Caption := 'JSON non valido';
    Exit;
  end;

  SavedPath := '';
  if Assigned(tvJson.Selected) and Assigned(tvJson.Selected.Data) then
    SavedPath := TJsonNodeMeta(tvJson.Selected.Data).JsonPath
  else if FLastSelectedPath <> '' then
    SavedPath := FLastSelectedPath;

  if (not FRebuildingTree) and (SavedPath <> '') then
    FLastSelectedPath := SavedPath;

  TargetNode := nil;
  FRebuildingTree := True;
  tvJson.Items.BeginUpdate;
  try
    ClearTreeNodes;
    FTotalNodes := 0;
    if Assigned(FRootData) then
    begin
      RootNode := AddJsonNodeRecursive(nil, 'root', '$', FRootData,
        LowerCase(Trim(FilterText)), Matches);
      if Assigned(RootNode) then
      begin
        if Trim(FilterText) <> '' then
          tvJson.FullExpand
        else
          RootNode.Expand(False);

        TargetNode := FindNodeByJsonPath(FLastSelectedPath);
        if Assigned(TargetNode) then
        begin
          ParentNode := TargetNode.Parent;
          while Assigned(ParentNode) do
          begin
            ParentNode.Expand(False);
            ParentNode := ParentNode.Parent;
          end;
          tvJson.Selected := TargetNode;
        end
        else
          tvJson.Selected := RootNode;
      end;
    end;
  finally
    tvJson.Items.EndUpdate;
  end;

  if Assigned(TargetNode) then
    TargetNode.MakeVisible
  else if Assigned(tvJson.Selected) then
    tvJson.Selected.MakeVisible;

  if Assigned(tvJson.Selected) and Assigned(tvJson.Selected.Data) then
    UpdateDetailsPanel(TJsonNodeMeta(tvJson.Selected.Data));

  FRebuildingTree := False;

  FTreeDirty := False;
  sbStatus.Panels[1].Text := Format('Nodi: %d', [FTotalNodes]);
  if Trim(FilterText) <> '' then
    lblNodeMatchCount.Caption := Format('Corrispondenze: %d', [Matches])
  else
    lblNodeMatchCount.Caption := Format('%d nodi totali', [FTotalNodes]);
end;

procedure TfrmMain.tvJsonCustomDrawItem(Sender: TCustomTreeView; Node: TTreeNode;
  State: TCustomDrawState; var DefaultDraw: Boolean);
var
  Meta: TJsonNodeMeta;
  R, RText, IconRect, DotRect: TRect;
  C: TCanvas;
  BtnX, TextX, TextY, IndentPx: Integer;
  LabelText, FilterLower: string;
  IsMatch, IsSelected: Boolean;
begin
  DefaultDraw := False;
  C := Sender.Canvas;
  R := Node.DisplayRect(False);
  RText := Node.DisplayRect(True);
  IndentPx := TTreeView(Sender).Indent;

  Meta := TJsonNodeMeta(Node.Data);
  FilterLower := LowerCase(Trim(edtNodeSearch.Text));
  IsMatch := Assigned(Meta) and (FilterLower <> '') and
    ((Pos(FilterLower, LowerCase(Meta.KeyName)) > 0) or
     (Pos(FilterLower, LowerCase(Meta.DisplayValue)) > 0));
  IsSelected := (cdsSelected in State) or Node.Selected;

  // Sfondo selezione o match ricerca in tempo reale
  if IsSelected then
    C.Brush.Color := $00CC7A00 // #007ACC MetaDarkStyle accent
  else if IsMatch then
    C.Brush.Color := CLR_MATCH_BG
  else
    C.Brush.Color := TTreeView(Sender).Color;

  C.FillRect(R);

  C.Font.Assign(TTreeView(Sender).Font);
  TextY := R.Top + ((R.Bottom - R.Top - C.TextHeight('Ag')) div 2);

  // Disegno pulsante espansione allineato alla zona htOnButton ([RText.Left - Indent .. RText.Left])
  BtnX := RText.Left - IndentPx + 4;
  if Node.HasChildren then
  begin
    C.Font.Color := $00A1A1AA;
    C.Brush.Style := bsClear;
    if Node.Expanded then
      C.TextOut(BtnX, TextY, 'v')
    else
      C.TextOut(BtnX, TextY, '>');
  end;

  // Icona personalizzata per ogni tipo di nodo JSON:
  // [] per Array, {} per Object, pallino blu per Stringhe, verde per Numeri, arancione per Boolean
  TextX := RText.Left + 2;
  IconRect := Rect(TextX, R.Top + 2, TextX + 20, R.Bottom - 2);
  C.Brush.Style := bsClear;

  if Assigned(Meta) then
  begin
    case Meta.NodeType of
      jtArray:
        begin
          C.Font.Name := 'JetBrains Mono';
          C.Font.Style := [fsBold];
          C.Font.Color := CLR_ARRAY_TEXT;
          C.TextOut(IconRect.Left, TextY, '[]');
        end;
      jtObject:
        begin
          C.Font.Name := 'JetBrains Mono';
          C.Font.Style := [fsBold];
          C.Font.Color := CLR_OBJECT_TEXT;
          C.TextOut(IconRect.Left, TextY, '{}');
        end;
      jtString:
        begin
          DotRect := Rect(IconRect.Left + 4, (R.Top + R.Bottom) div 2 - 5,
                          IconRect.Left + 14, (R.Top + R.Bottom) div 2 + 5);
          C.Brush.Style := bsSolid;
          C.Brush.Color := CLR_STRING_BLUE;
          C.Pen.Color := CLR_STRING_BLUE;
          C.Ellipse(DotRect);
        end;
      jtNumber:
        begin
          DotRect := Rect(IconRect.Left + 4, (R.Top + R.Bottom) div 2 - 5,
                          IconRect.Left + 14, (R.Top + R.Bottom) div 2 + 5);
          C.Brush.Style := bsSolid;
          C.Brush.Color := CLR_NUMBER_GREEN;
          C.Pen.Color := CLR_NUMBER_GREEN;
          C.Ellipse(DotRect);
        end;
      jtBoolean:
        begin
          DotRect := Rect(IconRect.Left + 4, (R.Top + R.Bottom) div 2 - 5,
                          IconRect.Left + 14, (R.Top + R.Bottom) div 2 + 5);
          C.Brush.Style := bsSolid;
          C.Brush.Color := CLR_BOOL_ORANGE;
          C.Pen.Color := CLR_BOOL_ORANGE;
          C.Ellipse(DotRect);
        end;
      else
        begin
          DotRect := Rect(IconRect.Left + 4, (R.Top + R.Bottom) div 2 - 5,
                          IconRect.Left + 14, (R.Top + R.Bottom) div 2 + 5);
          C.Brush.Style := bsSolid;
          C.Brush.Color := CLR_NULL_GRAY;
          C.Pen.Color := CLR_NULL_GRAY;
          C.Ellipse(DotRect);
        end;
    end;

    Inc(TextX, 24);
    C.Brush.Style := bsClear;
    C.Font.Name := 'JetBrains Mono';
    C.Font.Style := [];
    C.Font.Color := $00F4F4F5;
    LabelText := Meta.KeyName + ' : ';
    C.TextOut(TextX, TextY, LabelText);
    Inc(TextX, C.TextWidth(LabelText));

    case Meta.NodeType of
      jtString:  C.Font.Color := $0093C5FD;
      jtNumber:  C.Font.Color := $0086EFAC;
      jtBoolean: C.Font.Color := $00FDBA74;
      else       C.Font.Color := $00A1A1AA;
    end;
    C.TextOut(TextX, TextY, Meta.DisplayValue);
  end;
end;

procedure TfrmMain.tvJsonMouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
var
  ClickedNode: TTreeNode;
  RText: TRect;
  BtnLeft, BtnRight: Integer;
begin
  if not (Button in [mbLeft, mbRight]) then Exit;
  ClickedNode := TTreeViewAccess(tvJson).GetNodeAtY(Y);
  if not Assigned(ClickedNode) then Exit;

  RText := ClickedNode.DisplayRect(True);
  BtnRight := RText.Left;
  BtnLeft := BtnRight - tvJson.Indent;

  // Se il clic cade esattamente sulla freccia '>' / 'v' di espansione, lascia gestire a LCL
  if (Button = mbLeft) and ClickedNode.HasChildren and (X >= BtnLeft) and (X < BtnRight) then
    Exit;

  if tvJson.Selected <> ClickedNode then
    tvJson.Selected := ClickedNode;
  if Assigned(ClickedNode.Data) then
    UpdateDetailsPanel(TJsonNodeMeta(ClickedNode.Data));
end;

procedure TfrmMain.tvJsonMouseUp(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
var
  ClickedNode: TTreeNode;
  RText: TRect;
  BtnLeft, BtnRight: Integer;
begin
  if Button <> mbLeft then Exit;
  ClickedNode := TTreeViewAccess(tvJson).GetNodeAtY(Y);
  if not Assigned(ClickedNode) then Exit;

  RText := ClickedNode.DisplayRect(True);
  BtnRight := RText.Left;
  BtnLeft := BtnRight - tvJson.Indent;
  if ClickedNode.HasChildren and (X >= BtnLeft) and (X < BtnRight) then
    Exit;

  if tvJson.Selected <> ClickedNode then
  begin
    tvJson.Selected := ClickedNode;
    if Assigned(ClickedNode.Data) then
      UpdateDetailsPanel(TJsonNodeMeta(ClickedNode.Data));
  end;
end;

procedure TfrmMain.tvJsonChange(Sender: TObject; Node: TTreeNode);
begin
  if Assigned(Node) and Assigned(Node.Data) then
    UpdateDetailsPanel(TJsonNodeMeta(Node.Data));
end;

function TfrmMain.JsonTypeToLabel(AType: TJSONtype): string;
begin
  case AType of
    jtObject:  Result := 'Object {}';
    jtArray:   Result := 'Array []';
    jtString:  Result := 'String';
    jtNumber:  Result := 'Number';
    jtBoolean: Result := 'Boolean';
    jtNull:    Result := 'Null';
  else
    Result := 'Unknown';
  end;
end;

procedure TfrmMain.UpdateDetailsPanel(Meta: TJsonNodeMeta);
var
  I: Integer;
  Obj: TJSONObject;
  Arr: TJSONArray;
  ChildMeta: TJsonNodeMeta;
begin
  if not FRebuildingTree then
    FLastSelectedPath := Meta.JsonPath;
  edtNodeName.Text := Meta.KeyName;
  edtNodeType.Text := JsonTypeToLabel(Meta.NodeType);
  edtNodePath.Text := Meta.JsonPath;
  memNodeValue.Text := Meta.Data.FormatJSON([], 2);

  grdProperties.RowCount := 1;
  if Meta.NodeType = jtObject then
  begin
    Obj := TJSONObject(Meta.Data);
    grdProperties.RowCount := Obj.Count + 1;
    for I := 0 to Obj.Count - 1 do
    begin
      ChildMeta := TJsonNodeMeta.Create(Obj.Names[I], Meta.JsonPath + '.' + Obj.Names[I], Obj.Items[I]);
      try
        grdProperties.Cells[0, I + 1] := ChildMeta.KeyName;
        grdProperties.Cells[1, I + 1] := ChildMeta.DisplayValue;
        grdProperties.Cells[2, I + 1] := JsonTypeToLabel(ChildMeta.NodeType);
      finally
        ChildMeta.Free;
      end;
    end;
  end
  else if Meta.NodeType = jtArray then
  begin
    Arr := TJSONArray(Meta.Data);
    grdProperties.RowCount := Arr.Count + 1;
    for I := 0 to Arr.Count - 1 do
    begin
      ChildMeta := TJsonNodeMeta.Create(Format('[%d]', [I]), Format('%s[%d]', [Meta.JsonPath, I]), Arr.Items[I]);
      try
        grdProperties.Cells[0, I + 1] := ChildMeta.KeyName;
        grdProperties.Cells[1, I + 1] := ChildMeta.DisplayValue;
        grdProperties.Cells[2, I + 1] := JsonTypeToLabel(ChildMeta.NodeType);
      finally
        ChildMeta.Free;
      end;
    end;
  end
  else
  begin
    grdProperties.RowCount := 2;
    grdProperties.Cells[0, 1] := Meta.KeyName;
    grdProperties.Cells[1, 1] := Meta.DisplayValue;
    grdProperties.Cells[2, 1] := JsonTypeToLabel(Meta.NodeType);
  end;
end;

procedure TfrmMain.edtNodeSearchChange(Sender: TObject);
begin
  RebuildTree(edtNodeSearch.Text);
end;

procedure TfrmMain.btnExpandAllClick(Sender: TObject);
begin
  tvJson.FullExpand;
end;

procedure TfrmMain.btnCollapseAllClick(Sender: TObject);
begin
  tvJson.FullCollapse;
end;

procedure TfrmMain.btnFormatJsonClick(Sender: TObject);
var
  ErrMsg: string;
begin
  if ParseJsonFromEditor(ErrMsg) and Assigned(FRootData) then
    synJson.Text := FRootData.FormatJSON([], 2)
  else
    ShowMessage('Impossibile formattare: ' + ErrMsg);
end;

procedure TfrmMain.btnMinifyJsonClick(Sender: TObject);
var
  ErrMsg: string;
begin
  if ParseJsonFromEditor(ErrMsg) and Assigned(FRootData) then
    synJson.Text := FRootData.AsJSON
  else
    ShowMessage('Impossibile comprimere: ' + ErrMsg);
end;

procedure TfrmMain.btnOpenFileClick(Sender: TObject);
begin
  if dlgOpen.Execute then
  begin
    FLastSelectedPath := '';
    synJson.Lines.LoadFromFile(dlgOpen.FileName);
    synJsonChange(nil);
    if pgcMain.ActivePage = tsTreeViewer then
      RebuildTree(edtNodeSearch.Text);
  end;
end;

procedure TfrmMain.btnExportClick(Sender: TObject);
var
  ErrMsg, OutputContent, Ext: string;
begin
  if not ParseJsonFromEditor(ErrMsg) then
  begin
    ShowMessage('JSON non valido: ' + ErrMsg);
    Exit;
  end;

  if dlgSave.Execute then
  begin
    Ext := LowerCase(ExtractFileExt(dlgSave.FileName));
    if Ext = '.csv' then
      OutputContent := ExportJsonToCSV(FRootData)
    else if Ext = '.xml' then
      OutputContent := ExportJsonToXML(FRootData)
    else if (Ext = '.yaml') or (Ext = '.yml') then
      OutputContent := ExportJsonToYAML(FRootData)
    else
      OutputContent := FRootData.FormatJSON([], 2);

    with TStringList.Create do
    try
      Text := OutputContent;
      SaveToFile(dlgSave.FileName);
    finally
      Free;
    end;
    sbStatus.Panels[0].Text := 'Esportato: ' + ExtractFileName(dlgSave.FileName);
  end;
end;

procedure TfrmMain.ExecuteCodeSearch(Backwards: Boolean);
var
  Opts: TSynSearchOptions;
  Count: Integer;
begin
  if edtCodeSearch.Text = '' then
  begin
    lblCodeMatchInfo.Caption := '';
    Exit;
  end;

  Opts := [];
  if chkCaseSensitive.Checked then Include(Opts, ssoMatchCase);
  if Backwards then Include(Opts, ssoBackwards);

  Count := synJson.SearchReplace(edtCodeSearch.Text, '', Opts);
  if Count = 0 then
    lblCodeMatchInfo.Caption := 'Nessun risultato'
  else
    lblCodeMatchInfo.Caption := Format('Riga %d, Col %d', [synJson.CaretY, synJson.CaretX]);
end;

procedure TfrmMain.edtCodeSearchChange(Sender: TObject);
begin
  ExecuteCodeSearch(False);
end;

procedure TfrmMain.edtCodeSearchKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_RETURN then
  begin
    ExecuteCodeSearch(ssShift in Shift);
    Key := 0;
  end;
end;

procedure TfrmMain.btnFindNextClick(Sender: TObject);
begin
  ExecuteCodeSearch(False);
end;

procedure TfrmMain.btnFindPrevClick(Sender: TObject);
begin
  ExecuteCodeSearch(True);
end;

end.
