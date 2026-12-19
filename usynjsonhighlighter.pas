unit uSynJsonHighlighter;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Graphics,
  LazEditTextAttributes, LazEditHighlighter;

type
  TJsonTokenKind = (jtkSpace, jtkSymbol, jtkKey, jtkString, jtkNumber, jtkIdentifier, jtkUnknown);

  { TSynJsonHighlighter }

  TSynJsonHighlighter = class(TLazEditCustomHighlighter)
  private
    FLineText: string;
    FLine: PChar;
    FLineLen: Integer;
    FTokenPos: Integer;
    FRun: Integer;
    FTokenID: TJsonTokenKind;
    FKeyAttri: TLazEditTextAttribute;
    FStringAttri: TLazEditTextAttribute;
    FNumberAttri: TLazEditTextAttribute;
    FSymbolAttri: TLazEditTextAttribute;
    FIdentifierAttri: TLazEditTextAttribute;
    FSpaceAttri: TLazEditTextAttribute;
    procedure SkipSpaces;
    function IsFollowedByColon(StartPos: Integer): Boolean;
  protected
    procedure InitForScanningLine; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure Next; override;
    function GetEol: Boolean; override;
    procedure GetTokenEx(out TokenStart: PChar; out TokenLength: Integer); override;
    function GetTokenAttribute: TLazEditTextAttribute; override;
    function GetToken: string; override;
    function GetTokenKind: Integer; override;
    function GetTokenPos: Integer; override;
    function GetTokenClassAttribute(ATkClass: TLazEditTokenClass;
      ATkDetails: TLazEditTokenDetails = []): TLazEditTextAttribute; override;
    property KeyAttri: TLazEditTextAttribute read FKeyAttri;
    property StringAttri: TLazEditTextAttribute read FStringAttri;
    property NumberAttri: TLazEditTextAttribute read FNumberAttri;
    property SymbolAttri: TLazEditTextAttribute read FSymbolAttri;
    property IdentifierAttri: TLazEditTextAttribute read FIdentifierAttri;
  end;

implementation

constructor TSynJsonHighlighter.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FKeyAttri := TLazEditTextAttribute.Create('Key', 'Key');
  FKeyAttri.Foreground := $00F3B478;
  AddAttribute(FKeyAttri);

  FStringAttri := TLazEditTextAttribute.Create('String', 'String');
  FStringAttri.Foreground := $0078B6E6;
  AddAttribute(FStringAttri);

  FNumberAttri := TLazEditTextAttribute.Create('Number', 'Number');
  FNumberAttri.Foreground := $0081E075;
  AddAttribute(FNumberAttri);

  FSymbolAttri := TLazEditTextAttribute.Create('Symbol', 'Symbol');
  FSymbolAttri.Foreground := $00D4D4D8;
  AddAttribute(FSymbolAttri);

  FIdentifierAttri := TLazEditTextAttribute.Create('Identifier', 'Identifier');
  FIdentifierAttri.Foreground := $00569CD6;
  AddAttribute(FIdentifierAttri);

  FSpaceAttri := TLazEditTextAttribute.Create('Space', 'Space');
  AddAttribute(FSpaceAttri);
end;

destructor TSynJsonHighlighter.Destroy;
begin
  inherited Destroy;
end;

procedure TSynJsonHighlighter.InitForScanningLine;
begin
  inherited InitForScanningLine;
  if Assigned(CurrentLines) and (LineIndex >= 0) and (LineIndex < CurrentLines.Count) then
    FLineText := CurrentLines[LineIndex]
  else
    FLineText := '';
  FLineLen := Length(FLineText);
  if FLineLen > 0 then
    FLine := PChar(FLineText)
  else
    FLine := nil;
  FRun := 0;
  Next;
end;

procedure TSynJsonHighlighter.SkipSpaces;
begin
  while (FRun < FLineLen) and (FLine[FRun] in [#1..#32]) do
    Inc(FRun);
end;

function TSynJsonHighlighter.IsFollowedByColon(StartPos: Integer): Boolean;
var
  P: Integer;
begin
  P := StartPos;
  while (P < FLineLen) and (FLine[P] in [' ', #9]) do
    Inc(P);
  Result := (P < FLineLen) and (FLine[P] = ':');
end;

procedure TSynJsonHighlighter.Next;
var
  Ch: Char;
  WordStr: string;
begin
  FTokenPos := FRun;
  if FRun >= FLineLen then
  begin
    FTokenID := jtkSpace;
    Exit;
  end;

  Ch := FLine[FRun];

  if Ch in [#1..#32] then
  begin
    FTokenID := jtkSpace;
    SkipSpaces;
    Exit;
  end;

  if Ch = '"' then
  begin
    Inc(FRun);
    while FRun < FLineLen do
    begin
      if FLine[FRun] = '\' then
      begin
        if FRun + 1 < FLineLen then
          Inc(FRun, 2)
        else
          Inc(FRun);
        Continue;
      end;
      if FLine[FRun] = '"' then
      begin
        Inc(FRun);
        Break;
      end;
      Inc(FRun);
    end;
    if IsFollowedByColon(FRun) then
      FTokenID := jtkKey
    else
      FTokenID := jtkString;
    Exit;
  end;

  if Ch in ['{', '}', '[', ']', ':', ','] then
  begin
    FTokenID := jtkSymbol;
    Inc(FRun);
    Exit;
  end;

  if (Ch in ['0'..'9']) or ((Ch = '-') and (FRun + 1 < FLineLen) and (FLine[FRun + 1] in ['0'..'9'])) then
  begin
    FTokenID := jtkNumber;
    Inc(FRun);
    while (FRun < FLineLen) and (FLine[FRun] in ['0'..'9', '.', 'e', 'E', '+', '-']) do
      Inc(FRun);
    Exit;
  end;

  if Ch in ['a'..'z', 'A'..'Z', '_'] then
  begin
    while (FRun < FLineLen) and (FLine[FRun] in ['a'..'z', 'A'..'Z', '0'..'9', '_']) do
      Inc(FRun);
    SetString(WordStr, FLine + FTokenPos, FRun - FTokenPos);
    if (WordStr = 'true') or (WordStr = 'false') or (WordStr = 'null') then
      FTokenID := jtkIdentifier
    else
      FTokenID := jtkUnknown;
    Exit;
  end;

  FTokenID := jtkUnknown;
  Inc(FRun);
end;

function TSynJsonHighlighter.GetEol: Boolean;
begin
  Result := FTokenPos >= FLineLen;
end;

procedure TSynJsonHighlighter.GetTokenEx(out TokenStart: PChar; out TokenLength: Integer);
begin
  TokenStart := FLine + FTokenPos;
  TokenLength := FRun - FTokenPos;
end;

function TSynJsonHighlighter.GetToken: string;
begin
  SetString(Result, FLine + FTokenPos, FRun - FTokenPos);
end;

function TSynJsonHighlighter.GetTokenAttribute: TLazEditTextAttribute;
begin
  case FTokenID of
    jtkSpace:      Result := FSpaceAttri;
    jtkSymbol:     Result := FSymbolAttri;
    jtkKey:        Result := FKeyAttri;
    jtkString:     Result := FStringAttri;
    jtkNumber:     Result := FNumberAttri;
    jtkIdentifier: Result := FIdentifierAttri;
  else
    Result := nil;
  end;
end;

function TSynJsonHighlighter.GetTokenKind: Integer;
begin
  Result := Ord(FTokenID);
end;

function TSynJsonHighlighter.GetTokenPos: Integer;
begin
  Result := FTokenPos;
end;

function TSynJsonHighlighter.GetTokenClassAttribute(ATkClass: TLazEditTokenClass;
  ATkDetails: TLazEditTokenDetails): TLazEditTextAttribute;
begin
  case ATkClass of
    tcWhiteSpace: Result := FSpaceAttri;
    tcSymbol:     Result := FSymbolAttri;
    tcKeyword:    Result := FKeyAttri;
    tcString:     Result := FStringAttri;
    tcIdentifier: Result := FIdentifierAttri;
  else
    Result := inherited GetTokenClassAttribute(ATkClass, ATkDetails);
  end;
end;

end.
