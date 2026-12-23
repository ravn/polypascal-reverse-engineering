program misc1;
{$R-}
var
  r: real;
  i: integer;
  x: integer;
  a: array[1..3] of integer;
  d: array[1..3] of integer;
begin
  r := pwrten(3); writeln(r);
  randomize;
  r := random; writeln(r);
  i := random(100); writeln(i);
  i := size(x); writeln(i);
  move(a, d, 6);
  d[1] := 7;
  move(d, a, 6);
  writeln(a[1]);
end.
