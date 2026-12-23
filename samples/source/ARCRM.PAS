program arrcm;
{$S-}
var
  a : array[1..3, 1..4] of integer;
begin
  a[2, 3] := 99;
  writeln(a[2, 3])
end.
