program s3d;
{$R-}
{$S+}
var
  a: array[1..7] of array[1..5] of array[1..3] of integer;
  i, j, k: integer;
begin
  for i := 1 to 7 do
    for j := 1 to 5 do
      for k := 1 to 3 do
        a[i, j, k] := i * 100 + j * 10 + k;
  writeln(a[3, 4, 2]);
end.
