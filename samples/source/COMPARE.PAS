program compare;
var
  a, b : integer;
begin
  a := 5;
  b := 3;
  if a = b then writeln(1) else writeln(0);
  if a > b then writeln(2) else writeln(0);
  if a < b then writeln(3) else writeln(0);
  if a <> b then writeln(4) else writeln(0);
  if a <= b then writeln(5) else writeln(0);
  if a >= b then writeln(6) else writeln(0)
end.
