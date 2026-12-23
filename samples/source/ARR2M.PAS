program arr2m;
{$S-}
var
  a : array[1..3, 1..4] of integer;
  i, j : integer;
begin
  for i := 1 to 3 do
    for j := 1 to 4 do
      a[i, j] := i * 10 + j;
  for i := 1 to 3 do
    for j := 1 to 4 do
      writeln(a[i, j])
end.
