program strconv;
{$R-}
var
  s: string[20];
  r: real;
begin
  r := 2.5;
  str(r, s);
  writeln(s);
  if 1.5 < 0.0 then writeln('lt') else writeln('ge');
end.
