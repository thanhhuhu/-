unit triads;

{$mode objfpc}{$H+}

interface

uses
  SysUtils, parser;

type
  { ===== Triad operations ===== }
  TTriadOp = (TRD_ASSIGN, TRD_AND, TRD_OR, TRD_XOR, TRD_NOT, TRD_SAME);

  { ===== Operand ===== }
  TOperandKind = (okVar, okLink, okConst);

  TOperand = record
    Kind: TOperandKind;
    Name: string;
    Value: Integer;
  end;

  { ===== Triad ===== }
  TTriad = record
    Op: TTriadOp;
    A1, A2: TOperand;
  end;

  { ===== Triad list ===== }
  TTriadList = class
  public
    Items: array of TTriad;
    procedure Add(const T: TTriad);
    function Count: Integer;
    destructor Destroy; override;
  end;

{ ===== EXPORT BẮT BUỘC ===== }
function OpVar(const S: string): TOperand;
function OpConst(V: Integer): TOperand;
function OpLink(I: Integer): TOperand;

function MakeTriad(Op: TTriadOp; const A1, A2: TOperand): TTriad;

function BuildTriads(AST: TASTNode): TTriadList;
function TriadsToText(TL: TTriadList): string;

implementation

{ ================= Operand helpers ================= }

function OpVar(const S: string): TOperand;
begin
  Result.Kind := okVar;
  Result.Name := S;
  Result.Value := 0;
end;

function OpConst(V: Integer): TOperand;
begin
  Result.Kind := okConst;
  Result.Name := '';
  Result.Value := V;
end;

function OpLink(I: Integer): TOperand;
begin
  Result.Kind := okLink;
  Result.Name := '';
  Result.Value := I;
end;

{ ================= Triad helpers ================= }

function MakeTriad(Op: TTriadOp; const A1, A2: TOperand): TTriad;
begin
  Result.Op := Op;
  Result.A1 := A1;
  Result.A2 := A2;
end;

procedure TTriadList.Add(const T: TTriad);
begin
  SetLength(Items, Length(Items) + 1);
  Items[High(Items)] := T;
end;

function TTriadList.Count: Integer;
begin
  Result := Length(Items);
end;

destructor TTriadList.Destroy;
begin
  SetLength(Items, 0);
  inherited;
end;

{ ================= Expression → Triads ================= }

function HexTextToInt(const S: string): Integer;
var
  P: Integer;
  HexPart: string;
begin
  P := Pos('0x', LowerCase(S));
  if P > 0 then
  begin
    HexPart := Copy(S, P + 2, Length(S));
    Result := StrToInt('$' + HexPart);
  end
  else
    Result := 0;
end;

function GenExpr(Node: TASTNode; TL: TTriadList): TOperand;
var
  L, R: TOperand;
begin
  if Node = nil then
  begin
    Result := OpConst(0);
    Exit;
  end;

  if Pos('ID:', Node.Text) = 1 then
  begin
    Result := OpVar(Copy(Node.Text, 4, MaxInt));
    Exit;
  end;

  if Pos('HEX:', Node.Text) = 1 then
  begin
    Result := OpConst(HexTextToInt(Node.Text));
    Exit;
  end;

  if Node.Text = 'not' then
  begin
    if Length(Node.Children) > 0 then
      L := GenExpr(Node.Children[0], TL)
    else
      L := OpConst(0);
    TL.Add(MakeTriad(TRD_NOT, L, OpConst(0)));
    Result := OpLink(TL.Count - 1);
    Exit;
  end;

  // Binary operators
  if Length(Node.Children) >= 2 then
  begin
    L := GenExpr(Node.Children[0], TL);
    R := GenExpr(Node.Children[1], TL);

    if Node.Text = 'and' then
      TL.Add(MakeTriad(TRD_AND, L, R))
    else if Node.Text = 'or' then
      TL.Add(MakeTriad(TRD_OR, L, R))
    else if Node.Text = 'xor' then
      TL.Add(MakeTriad(TRD_XOR, L, R))
    else
      raise Exception.Create('Unknown AST node: ' + Node.Text);

    Result := OpLink(TL.Count - 1);
  end
  else
  begin
    Result := OpConst(0);
  end;
end;

{ ================= Build triads ================= }

function BuildTriads(AST: TASTNode): TTriadList;
var
  i: Integer;
  AssignNode: TASTNode;
  ExprOp: TOperand;
  VarName: string;
begin
  Result := TTriadList.Create;
  if (AST = nil) or (Length(AST.Children) = 0) then Exit;

  for i := 0 to High(AST.Children) do
  begin
    AssignNode := AST.Children[i];

    if Length(AssignNode.Children) >= 2 then
    begin
      VarName := Copy(AssignNode.Children[0].Text, 4, MaxInt);
      ExprOp := GenExpr(AssignNode.Children[1], Result);
      Result.Add(MakeTriad(TRD_ASSIGN, OpVar(VarName), ExprOp));
    end;
  end;
end;

{ ================= Output ================= }

function OpToStr(Op: TTriadOp): string;
begin
  case Op of
    TRD_ASSIGN: Result := ':=';
    TRD_AND:    Result := 'and';
    TRD_OR:     Result := 'or';
    TRD_XOR:    Result := 'xor';
    TRD_NOT:    Result := 'not';
    TRD_SAME:   Result := 'same';
  end;
end;

function OperandToStr(const O: TOperand): string;
begin
  case O.Kind of
    okVar:   Result := O.Name;
    okConst:
      begin
        if O.Value = 0 then
          Result := '0x0'
        else
          Result := 'x' + IntToStr(O.Value);  // "x3" not "0x3"
      end;
    okLink:  Result := '^' + IntToStr(O.Value);
  end;
end;

function TriadsToText(TL: TTriadList): string;
var
  i: Integer;
begin
  Result := '';
  if TL = nil then Exit;

  for i := 0 to TL.Count - 1 do
    Result += Format('%d: %-6s (%s, %s)'#13#10,
      [i,
       OpToStr(TL.Items[i].Op),
       OperandToStr(TL.Items[i].A1),
       OperandToStr(TL.Items[i].A2)]);
end;

end.
