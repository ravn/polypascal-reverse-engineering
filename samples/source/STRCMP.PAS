program strcmp;
{$R-}
var
  a, b: string[10];
begin
  a := 'apple'; b := 'banana';
  if a < b then writeln('lt') else writeln('ge');
  if a <= b then writeln('le') else writeln('gt');
  if a > b then writeln('gt') else writeln('le');
  if a >= b then writeln('ge') else writeln('lt');
  if a = b then writeln('eq') else writeln('ne');
  if a <> b then writeln('ne') else writeln('eq');
end.
