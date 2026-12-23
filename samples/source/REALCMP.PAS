program realcmp;
{$R-}
var
  x, y: real;
begin
  x := 1.5; y := 2.5;
  if x < y then writeln('lt') else writeln('ge');
  if x <= y then writeln('le') else writeln('gt');
  if x > y then writeln('gt') else writeln('le');
  if x >= y then writeln('ge') else writeln('lt');
  if x = y then writeln('eq') else writeln('ne');
  if x <> y then writeln('ne') else writeln('eq');
end.
