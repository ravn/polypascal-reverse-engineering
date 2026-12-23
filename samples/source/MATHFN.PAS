program mathfn;
{$R-}
var
  x: real;
  i: integer;
begin
  x := 1.0;
  writeln(arctan(x));
  writeln(abs(x - 3.0));
  writeln(sqrt(2.0));
  writeln(frac(2.7));
  writeln(int(2.7));
  i := trunc(2.7);
  writeln(i);
  i := round(2.7);
  writeln(i);
end.
