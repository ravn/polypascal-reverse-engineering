program realio;
{$R-}
var
  x, y: real;
begin
  readln(x);
  writeln(x);
  writeln(sqr(x));
  writeln(exp(x));
  writeln(ln(x));
  writeln(sin(x));
  writeln(cos(x));
  y := 2.5;
  if x > y then writeln('gt') else writeln('le');
  if x = y then writeln('eq') else writeln('ne');
end.
