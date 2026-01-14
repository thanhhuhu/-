unit lexer;
{$mode objfpc}{$H+}

interface

type
  TToken = record
    Kind: string;
    Value: string;
    Line: Integer;
    Col: Integer;
  end;
  TTokenList = array of TToken;

function LexAnalyze(const Src: string): TTokenList;

implementation

uses SysUtils;

function IsLetter(C: Char): Boolean;
begin
  Result := (C in ['a'..'z']) or (C in ['A'..'Z']);
end;

function IsDigit(C: Char): Boolean;
begin
  Result := (C in ['0'..'9']);
end;

function IsHexDigit(C: Char): Boolean;
begin
  Result := (C in ['0'..'9']) or (C in ['a'..'f']) or (C in ['A'..'F']);
end;

procedure AddToken(var L: TTokenList; const K, V: string; Line, Col: Integer);
var
  T: TToken;
begin
  T.Kind := K;
  T.Value := V;
  T.Line := Line;
  T.Col := Col;
  SetLength(L, Length(L) + 1);
  L[High(L)] := T;
end;

function LexAnalyze(const Src: string): TTokenList;
var
  i, line, col, startCol: Integer;
  ch: Char;
  buf: string;
begin
  SetLength(Result, 0);
  i := 1;
  line := 1;
  col := 1;

  while i <= Length(Src) do
  begin
    ch := Src[i];


    if ch in [' ', #9] then
    begin
      Inc(i); Inc(col);
      Continue;
    end;

    if ch = #13 then
    begin
      Inc(i);
      if (i <= Length(Src)) and (Src[i] = #10) then Inc(i);
      Inc(line);
      col := 1;
      Continue;
    end;
    if ch = #10 then
    begin
      Inc(i);
      Inc(line);
      col := 1;
      Continue;
    end;


    if (ch = '0') and (i < Length(Src)) and ((Src[i+1] = 'x') or (Src[i+1] = 'X')) then
    begin
      buf := '0x';
      startCol := col;
      Inc(i, 2); // skip '0x'
      Inc(col, 2);

      if (i > Length(Src)) or not IsHexDigit(Src[i]) then
        raise Exception.CreateFmt('Lex error: invalid hex literal (line %d, col %d)', [line, startCol]);

      while (i <= Length(Src)) and IsHexDigit(Src[i]) do
      begin
        buf += Src[i];
        Inc(i);
        Inc(col);
      end;

      AddToken(Result, 'HEX', buf, line, startCol);
      Continue;
    end;


    if IsLetter(ch) then
    begin
      buf := '';
      startCol := col;
      while (i <= Length(Src)) and (IsLetter(Src[i]) or IsDigit(Src[i]) or (Src[i] = '_')) do
      begin
        buf += Src[i];
        Inc(i);
        Inc(col);
      end;

      buf := LowerCase(buf);
      if buf = 'or' then
        AddToken(Result, 'OR', buf, line, startCol)
      else if buf = 'and' then
        AddToken(Result, 'AND', buf, line, startCol)
      else if buf = 'not' then
        AddToken(Result, 'NOT', buf, line, startCol)
      else if buf = 'xor' then
        AddToken(Result, 'XOR', buf, line, startCol)
      else
        AddToken(Result, 'ID', buf, line, startCol);
      Continue;
    end;


    if (ch = ':') and (i < Length(Src)) and (Src[i+1] = '=') then
    begin
      AddToken(Result, 'ASSIGN', ':=', line, col);
      Inc(i, 2);
      Inc(col, 2);
      Continue;
    end;


    case ch of
      '(':
        begin
          AddToken(Result, 'LPAREN', '(', line, col);
          Inc(i); Inc(col);
          Continue;
        end;
      ')':
        begin
          AddToken(Result, 'RPAREN', ')', line, col);
          Inc(i); Inc(col);
          Continue;
        end;
      ';':
        begin
          AddToken(Result, 'SEMI', ';', line, col);
          Inc(i); Inc(col);
          Continue;
        end;
    end;


    if ch < #32 then
      raise Exception.CreateFmt('Ошибка лексера: недопустимый управляющий символ #%d (строка %d, столбец %d)', [Ord(ch), line, col])
    else
      raise Exception.CreateFmt('Ошибка лексера: неизвестный символ "%s" (строка %d, столбец %d)', [ch, line, col]);
  end;

  AddToken(Result, 'EOF', '', line, col);
end;

end.
