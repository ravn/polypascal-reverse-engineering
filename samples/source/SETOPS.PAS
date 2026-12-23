program setops;
{$R-}
type
  intset = set of 0..31;
var
  a, b, c: intset;
begin
  a := [1, 2, 3, 5];
  b := [2, 3, 4];
  c := a + b;
  writeln(1 in c, 2 in c, 4 in c);
  c := a - b;
  writeln(1 in c, 2 in c, 5 in c);
  c := a * b;
  writeln(2 in c, 1 in c, 4 in c);
  c := [1..3];
  writeln(0 in c, 1 in c, 3 in c, 4 in c);
end.
