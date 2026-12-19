unit uJsonExporter;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, TypInfo, fpjson;

function ExportJsonToCSV(Data: TJSONData): string;
function ExportJsonToXML(Data: TJSONData; const RootTag: string = 'root'): string;
function ExportJsonToYAML(Data: TJSONData; Indent: Integer = 0): string;

implementation

function EscapeCsvField(const S: string): string;
begin
  if (Pos(',', S) > 0) or (Pos('"', S) > 0) or (Pos(#10, S) > 0) or (Pos(#13, S) > 0) then
    Result := '"' + StringReplace(S, '"', '""', [rfReplaceAll]) + '"'
  else
    Result := S;
end;

function JsonValueToPlainString(Data: TJSONData): string;
begin
  if not Assigned(Data) or (Data.JSONType = jtNull) then
    Result := ''
  else if Data.JSONType in [jtObject, jtArray] then
    Result := Data.AsJSON
  else
    Result := Data.AsString;
end;

function ExportJsonToCSV(Data: TJSONData): string;
var
  SL, Headers: TStringList;
  Arr: TJSONArray;
  Obj: TJSONObject;
  I, J: Integer;
  Line, Key: string;
  Val: TJSONData;
begin
  SL := TStringList.Create;
  Headers := TStringList.Create;
  try
    if Data.JSONType = jtArray then
    begin
      Arr := TJSONArray(Data);
      if (Arr.Count > 0) and (Arr.Items[0].JSONType = jtObject) then
      begin
        Headers.Duplicates := dupIgnore;
        Headers.Sorted := False;
        for I := 0 to Arr.Count - 1 do
          if Arr.Items[I].JSONType = jtObject then
          begin
            Obj := TJSONObject(Arr.Items[I]);
            for J := 0 to Obj.Count - 1 do
              if Headers.IndexOf(Obj.Names[J]) < 0 then
                Headers.Add(Obj.Names[J]);
          end;

        Line := '';
        for J := 0 to Headers.Count - 1 do
        begin
          if J > 0 then Line := Line + ',';
          Line := Line + EscapeCsvField(Headers[J]);
        end;
        SL.Add(Line);

        for I := 0 to Arr.Count - 1 do
        begin
          Line := '';
          if Arr.Items[I].JSONType = jtObject then
          begin
            Obj := TJSONObject(Arr.Items[I]);
            for J := 0 to Headers.Count - 1 do
            begin
              if J > 0 then Line := Line + ',';
              Val := Obj.Find(Headers[J]);
              if Assigned(Val) then
                Line := Line + EscapeCsvField(JsonValueToPlainString(Val))
              else
                Line := Line + '';
            end;
          end;
          SL.Add(Line);
        end;
      end
      else
      begin
        SL.Add('index,value');
        for I := 0 to Arr.Count - 1 do
          SL.Add(Format('%d,%s', [I, EscapeCsvField(Arr.Items[I].AsJSON)]));
      end;
    end
    else if Data.JSONType = jtObject then
    begin
      Obj := TJSONObject(Data);
      SL.Add('key,value,type');
      for I := 0 to Obj.Count - 1 do
      begin
        Key := Obj.Names[I];
        SL.Add(Format('%s,%s,%s', [
          EscapeCsvField(Key),
          EscapeCsvField(Obj.Items[I].AsJSON),
          GetEnumName(TypeInfo(TJSONtype), Ord(Obj.Items[I].JSONType))
        ]));
      end;
    end
    else
      SL.Add('value' + LineEnding + EscapeCsvField(Data.AsJSON));

    Result := SL.Text;
  finally
    Headers.Free;
    SL.Free;
  end;
end;

function EscapeXml(const S: string): string;
begin
  Result := StringReplace(S, '&', '&amp;', [rfReplaceAll]);
  Result := StringReplace(Result, '<', '&lt;', [rfReplaceAll]);
  Result := StringReplace(Result, '>', '&gt;', [rfReplaceAll]);
  Result := StringReplace(Result, '"', '&quot;', [rfReplaceAll]);
end;

function ExportJsonNodeXML(Data: TJSONData; const TagName: string; Depth: Integer): string;
var
  Pad: string;
  I: Integer;
  Obj: TJSONObject;
  Arr: TJSONArray;
begin
  Pad := StringOfChar(' ', Depth * 2);
  if Data.JSONType = jtObject then
  begin
    Obj := TJSONObject(Data);
    Result := Pad + '<' + TagName + '>' + LineEnding;
    for I := 0 to Obj.Count - 1 do
      Result := Result + ExportJsonNodeXML(Obj.Items[I], Obj.Names[I], Depth + 1);
    Result := Result + Pad + '</' + TagName + '>' + LineEnding;
  end
  else if Data.JSONType = jtArray then
  begin
    Arr := TJSONArray(Data);
    Result := Pad + '<' + TagName + '>' + LineEnding;
    for I := 0 to Arr.Count - 1 do
      Result := Result + ExportJsonNodeXML(Arr.Items[I], 'item', Depth + 1);
    Result := Result + Pad + '</' + TagName + '>' + LineEnding;
  end
  else if Data.JSONType = jtNull then
    Result := Pad + '<' + TagName + ' nil="true" />' + LineEnding
  else
    Result := Pad + '<' + TagName + '>' + EscapeXml(Data.AsString) + '</' + TagName + '>' + LineEnding;
end;

function ExportJsonToXML(Data: TJSONData; const RootTag: string): string;
begin
  Result := '<?xml version="1.0" encoding="UTF-8"?>' + LineEnding +
            ExportJsonNodeXML(Data, RootTag, 0);
end;

function ExportJsonToYAML(Data: TJSONData; Indent: Integer): string;
var
  Pad: string;
  I: Integer;
  Obj: TJSONObject;
  Arr: TJSONArray;
begin
  Pad := StringOfChar(' ', Indent * 2);
  Result := '';
  if Data.JSONType = jtObject then
  begin
    Obj := TJSONObject(Data);
    for I := 0 to Obj.Count - 1 do
    begin
      if Obj.Items[I].JSONType in [jtObject, jtArray] then
        Result := Result + Pad + Obj.Names[I] + ':' + LineEnding +
                  ExportJsonToYAML(Obj.Items[I], Indent + 1)
      else
        Result := Result + Pad + Obj.Names[I] + ': ' + Obj.Items[I].AsJSON + LineEnding;
    end;
  end
  else if Data.JSONType = jtArray then
  begin
    Arr := TJSONArray(Data);
    for I := 0 to Arr.Count - 1 do
    begin
      if Arr.Items[I].JSONType in [jtObject, jtArray] then
        Result := Result + Pad + '-' + LineEnding +
                  ExportJsonToYAML(Arr.Items[I], Indent + 1)
      else
        Result := Result + Pad + '- ' + Arr.Items[I].AsJSON + LineEnding;
    end;
  end
  else
    Result := Pad + Data.AsJSON + LineEnding;
end;

end.
