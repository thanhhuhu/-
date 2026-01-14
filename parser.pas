unit parser;

{$mode objfpc}{$H+}

interface

uses
  SysUtils, lexer;

type
  TASTNode = class
    Text: string;
    Children: array of TASTNode;
    destructor Destroy; override;
  end;

function ParseProgram(const Tokens: TTokenList): TASTNode;

implementation

var
  Tok: TTokenList;
  Pos: Integer;

{ ===== Forward declarations ===== }
function ParseExpr: TASTNode; forward;
function ParseOrXor: TASTNode; forward;
function ParseAnd: TASTNode; forward;
function ParseUnary: TASTNode; forward;
function ParsePrimary: TASTNode; forward;
function ParseStatement: TASTNode; forward;

{ ===== AST helpers ===== }
function NewNode(const S: string): TASTNode;
begin
  Result := TASTNode.Create;
  Result.Text := S;
  SetLength(Result.Children, 0);
end;

procedure AddChild(P, C: TASTNode);
begin
  if (P = nil) or (C = nil) then Exit;
  SetLength(P.Children, Length(P.Children) + 1);
  P.Children[High(P.Children)] := C;
end;

destructor TASTNode.Destroy;
var
  i: Integer;
begin
  for i := 0 to High(Children) do
    Children[i].Free;
  SetLength(Children, 0);
  inherited;
end;

{ ===== Token helpers ===== }
function Cur: TToken;
begin
  if Pos < Length(Tok) then
    Result := Tok[Pos]
  else
  begin
    Result.Kind := 'EOF';
    Result.Value := '';
    Result.Line := -1;
    Result.Col := -1;
  end;
end;

procedure RaiseParseError(const ExpectKind: string);
begin
  raise Exception.CreateFmt(
    'Parser error: expected %s but got %s (line %d, col %d)',
    [ExpectKind, Cur.Kind, Cur.Line, Cur.Col]
  );
end;

procedure Eat(const K: string);
begin
  if Cur.Kind <> K then
    RaiseParseError(K);
  Inc(Pos);
end;

function CurIs(const K: string): Boolean;
begin
  Result := Cur.Kind = K;
end;

{ ===== Parsing ===== }

function ParsePrimary: TASTNode;
begin
  if CurIs('LPAREN') then
  begin
    Eat('LPAREN');
    Result := ParseExpr;
    Eat('RPAREN');
    Exit;
  end;

  if CurIs('HEX') then
  begin
    Result := NewNode('HEX:' + Cur.Value);
    Eat('HEX');
    Exit;
  end;

  if CurIs('ID') then
  begin
    Result := NewNode('ID:' + Cur.Value);
    Eat('ID');
    Exit;
  end;

  raise Exception.CreateFmt(
    'Unexpected token %s (line %d, col %d)',
    [Cur.Kind, Cur.Line, Cur.Col]
  );
end;

function ParseUnary: TASTNode;
var
  N: TASTNode;
begin
  // not(F) — строго по грамматике
  if CurIs('NOT') then
  begin
    N := NewNode('not');
    Eat('NOT');
    Eat('LPAREN');
    AddChild(N, ParseExpr);
    Eat('RPAREN');
    Result := N;
    Exit;
  end;

  Result := ParsePrimary;
end;

function ParseAnd: TASTNode;
var
  Left, Right, N: TASTNode;
begin
  Left := ParseUnary;

  while CurIs('AND') do
  begin
    N := NewNode('and');
    Eat('AND');
    Right := ParseUnary;
    AddChild(N, Left);
    AddChild(N, Right);
    Left := N;
  end;

  Result := Left;
end;

function ParseOrXor: TASTNode;
var
  Left, Right, N: TASTNode;
begin
  Left := ParseAnd;

  while CurIs('OR') or CurIs('XOR') do
  begin
    if CurIs('OR') then
    begin
      N := NewNode('or');
      Eat('OR');
    end
    else
    begin
      N := NewNode('xor');
      Eat('XOR');
    end;

    Right := ParseAnd;
    AddChild(N, Left);
    AddChild(N, Right);
    Left := N;
  end;

  Result := Left;
end;

function ParseExpr: TASTNode;
begin
  Result := ParseOrXor;
end;

function ParseStatement: TASTNode;
var
  N: TASTNode;
  IdName: string;
begin
  if not CurIs('ID') then
    RaiseParseError('ID');

  IdName := Cur.Value;
  N := NewNode(':=');
  AddChild(N, NewNode('ID:' + IdName));
  Eat('ID');
  Eat('ASSIGN');
  AddChild(N, ParseExpr);
  Eat('SEMI');

  Result := N;
end;

function ParseProgram(const Tokens: TTokenList): TASTNode;
var
  Root, Stmt: TASTNode;
begin
  Tok := Tokens;
  Pos := 0;

  Root := NewNode('Program');

  while Cur.Kind <> 'EOF' do
  begin
    Stmt := ParseStatement;
    AddChild(Root, Stmt);
  end;

  Result := Root;
end;

end.

