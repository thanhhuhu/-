unit Unit1;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, Graphics, Dialogs,
  StdCtrls, ExtCtrls, ComCtrls, Grids, Menus,
  lexer, parser, triads, optimizer;

type
  { TForm1 }
  TForm1 = class(TForm)
    BtnLoad: TButton;
    BtnAnalyze: TButton;
    EditFileName: TEdit;
    LabelFile: TLabel;
    MemoSource: TMemo;
    MemoTriadSrc: TMemo;
    MemoTriadFold: TMemo;
    MemoTriadOpt: TMemo;
    PageControl1: TPageControl;
    TabSource: TTabSheet;
    TabTokens: TTabSheet;
    TabTriads: TTabSheet;
    TabTree: TTabSheet;
    StringGrid1: TStringGrid;
    TreeSyntax: TTreeView;

    procedure FormCreate(Sender: TObject);
    procedure BtnLoadClick(Sender: TObject);
    procedure BtnAnalyzeClick(Sender: TObject);
    procedure MemoSourceChange(Sender: TObject);
    procedure PageControl1Change(Sender: TObject);

  private
    procedure AddAST(Node: TASTNode; AParent: TTreeNode);
    procedure ShowTokens(const Tokens: TTokenList);
  end;

var
  Form1: TForm1;

implementation

{$R *.lfm}

{ ================= Form Create ================= }

procedure TForm1.FormCreate(Sender: TObject);
begin
  // Initialize
  PageControl1.ActivePage := TabSource;
  EditFileName.Text := 'test.txt';

  // Setup StringGrid
  StringGrid1.ColCount := 5;
  StringGrid1.FixedRows := 1;
  StringGrid1.RowCount := 1;

  StringGrid1.Cells[0,0] := '№';
  StringGrid1.Cells[1,0] := 'Тип';
  StringGrid1.Cells[2,0] := 'Значение';
  StringGrid1.Cells[3,0] := 'Строка';
  StringGrid1.Cells[4,0] := 'Столбец';

  StringGrid1.ColWidths[0] := 40;
  StringGrid1.ColWidths[1] := 80;
  StringGrid1.ColWidths[2] := 100;
  StringGrid1.ColWidths[3] := 60;
  StringGrid1.ColWidths[4] := 60;
end;

{ ================= Load source ================= }

procedure TForm1.BtnLoadClick(Sender: TObject);
begin
  if Trim(EditFileName.Text) = '' then
  begin
    ShowMessage('Пожалуйста, укажите имя файла');
    Exit;
  end;

  if not FileExists(EditFileName.Text) then
  begin
    ShowMessage('Файл не найден: ' + EditFileName.Text);
    Exit;
  end;

  try
    MemoSource.Lines.LoadFromFile(EditFileName.Text);
    PageControl1.ActivePage := TabSource;
  except
    on E: Exception do
      ShowMessage('Ошибка загрузки файла: ' + E.Message);
  end;
end;

{ ================= Analyze ================= }

procedure TForm1.BtnAnalyzeClick(Sender: TObject);
var
  Src: string;
  Tokens: TTokenList;
  AST: TASTNode;
  TL, TLFold, TLOpt: TTriadList;
begin
  // Clear outputs
  StringGrid1.RowCount := 1;
  TreeSyntax.Items.Clear;
  MemoTriadSrc.Clear;
  MemoTriadFold.Clear;
  MemoTriadOpt.Clear;

  AST := nil;
  TL := nil;
  TLFold := nil;
  TLOpt := nil;

  try
    Src := MemoSource.Text;
    if Trim(Src) = '' then
    begin
      ShowMessage('Исходный код пуст');
      Exit;
    end;

    { ===== LEXER ===== }
    Tokens := LexAnalyze(Src);
    ShowTokens(Tokens);

    { ===== PARSER ===== }
    AST := ParseProgram(Tokens);

    { ===== SYNTAX TREE ===== }
    TreeSyntax.Items.BeginUpdate;
    try
      TreeSyntax.Items.Clear;
      if AST <> nil then
        AddAST(AST, nil);
      TreeSyntax.FullExpand;
    finally
      TreeSyntax.Items.EndUpdate;
    end;

    { ===== TRIADS - ИСХОДНЫЕ ===== }
    TL := BuildTriads(AST);
    MemoTriadSrc.Lines.Text :=
      '=== ИСХОДНЫЕ ===' + LineEnding + LineEnding +
      TriadsToText(TL);

    { ===== TRIADS - СВЕРТКА (C) ===== }
    TLFold := FoldTriads(TL);
    MemoTriadFold.Lines.Text :=
      '=== СВЕРТКА (C) ===' + LineEnding + LineEnding +
      TriadsToText(TLFold);

    { ===== TRIADS - ОПТИМИЗАЦИЯ (Same) ===== }
    TLOpt := OptimizeTriads(TL);  // Use TL, not TLFold
    MemoTriadOpt.Lines.Text :=
      '=== ОПТИМИЗАЦИЯ (Same) ===' + LineEnding + LineEnding +
      TriadsToText(TLOpt);

    PageControl1.ActivePage := TabTriads;
    ShowMessage('Анализ успешно завершён!');

  except
    on E: Exception do
    begin
      ShowMessage('Ошибка анализа: ' + E.Message);
      MemoTriadSrc.Lines.Add('ОШИБКА: ' + E.Message);
    end;
  end;

  // Cleanup
  if Assigned(AST) then AST.Free;
  if Assigned(TL) then TL.Free;
  if Assigned(TLFold) then TLFold.Free;
  if Assigned(TLOpt) then TLOpt.Free;
end;

procedure TForm1.MemoSourceChange(Sender: TObject);
begin
  // Can add auto-save or real-time validation here
end;

procedure TForm1.PageControl1Change(Sender: TObject);
begin
  // Can add tab-specific actions here
end;

{ ================= Show tokens ================= }

procedure TForm1.ShowTokens(const Tokens: TTokenList);
var
  i: Integer;
begin
  StringGrid1.RowCount := Length(Tokens) + 1;

  for i := 0 to High(Tokens) do
  begin
    StringGrid1.Cells[0, i+1] := IntToStr(i + 1);
    StringGrid1.Cells[1, i+1] := Tokens[i].Kind;
    StringGrid1.Cells[2, i+1] := Tokens[i].Value;
    StringGrid1.Cells[3, i+1] := IntToStr(Tokens[i].Line);
    StringGrid1.Cells[4, i+1] := IntToStr(Tokens[i].Col);
  end;
end;

{ ================= Syntax tree ================= }

procedure TForm1.AddAST(Node: TASTNode; AParent: TTreeNode);
var
  T: TTreeNode;
  i: Integer;
begin
  if Node = nil then Exit;

  if AParent = nil then
    T := TreeSyntax.Items.Add(nil, Node.Text)
  else
    T := TreeSyntax.Items.AddChild(AParent, Node.Text);

  for i := 0 to High(Node.Children) do
    AddAST(Node.Children[i], T);
end;

end.
