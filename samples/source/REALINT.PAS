program realint;
{$R-}
var
  x: real;
begin
  x := 1.5;
  if x < 0 then writeln('lt') else writeln('ge');
  if x > 0 then writeln('gt') else writeln('le');
  x := x + 1;
  writeln(x);
end.
