unit optimizer;

{$mode objfpc}{$H+}

interface

uses triads, SysUtils;

function FoldTriads(TL: TTriadList): TTriadList;
function OptimizeTriads(TL: TTriadList): TTriadList;

implementation

{ ===== So sánh 2 triads ===== }
function SameTriad(const A, B: TTriad): Boolean;
begin
  Result :=
    (A.Op = B.Op) and
    (A.A1.Kind = B.A1.Kind) and
    (A.A2.Kind = B.A2.Kind) and
    (A.A1.Value = B.A1.Value) and
    (A.A2.Value = B.A2.Value) and
    (A.A1.Name = B.A1.Name) and
    (A.A2.Name = B.A2.Name);
end;

{ ===== СВЁРТКА - Gộp liên tiếp ===== }
function FoldTriads(TL: TTriadList): TTriadList;
var
  i, cnt: Integer;
begin
  Result := TTriadList.Create;
  if (TL = nil) or (TL.Count = 0) then Exit;

  i := 0;
  while i < TL.Count do
  begin
    cnt := 1;
    while (i + cnt < TL.Count) and SameTriad(TL.Items[i], TL.Items[i + cnt]) do
      Inc(cnt);

    Result.Add(TL.Items[i]);
    if cnt > 1 then
      Result.Add(MakeTriad(TRD_SAME, OpLink(Result.Count - 1), OpConst(cnt - 1)));

    Inc(i, cnt);
  end;
end;

{ ===== ОПТИМИЗАЦИЯ - Common Subexpression Elimination ===== }
function OptimizeTriads(TL: TTriadList): TTriadList;
var
  i, j: Integer;
  processed: array of Boolean;
  dupCount: Integer;
begin
  Result := TTriadList.Create;
  if (TL = nil) or (TL.Count = 0) then Exit;

  SetLength(processed, TL.Count);
  for i := 0 to TL.Count - 1 do
    processed[i] := False;

  for i := 0 to TL.Count - 1 do
  begin
    if processed[i] then Continue;

    // Bỏ qua assignment (chỉ optimize expressions)
    if TL.Items[i].Op = TRD_ASSIGN then
    begin
      Result.Add(TL.Items[i]);
      processed[i] := True;
      Continue;
    end;

    // Đếm số lần triad này xuất hiện
    dupCount := 0;
    for j := i + 1 to TL.Count - 1 do
    begin
      if not processed[j] and
         (TL.Items[j].Op <> TRD_ASSIGN) and
         SameTriad(TL.Items[i], TL.Items[j]) then
      begin
        Inc(dupCount);
        processed[j] := True;
      end;
    end;

    // Thêm triad đầu tiên
    Result.Add(TL.Items[i]);
    processed[i] := True;

    // Nếu có duplicates, thêm SAME
    if dupCount > 0 then
      Result.Add(MakeTriad(TRD_SAME, OpLink(Result.Count - 1), OpConst(dupCount)));
  end;

  SetLength(processed, 0);
end;

end.
