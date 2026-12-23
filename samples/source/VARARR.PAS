program vararr;
{$R-}
type
  list = array[1..5] of integer;
procedure swap(VAR a: list; i, j: integer);
var
  t: integer;
begin
  t := a[i];
  a[i] := a[j];
  a[j] := t;
end;
var
  arr: list;
begin
  arr[1] := 10; arr[2] := 20; arr[3] := 30;
  arr[4] := 40; arr[5] := 50;
  swap(arr, 1, 5);
  writeln(arr[1], ' ', arr[5]);
end.
