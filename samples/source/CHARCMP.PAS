program charcmp;
{$R-}
var
  c: char;
  i: integer;
begin
  c := chr(65);
  writeln(c);
  i := ord('A');
  writeln(i);
  if 'a' < 'b' then writeln('lt') else writeln('ge');
  if 'a' <= 'b' then writeln('le') else writeln('gt');
  if 'b' > 'a' then writeln('gt') else writeln('le');
  if 'b' >= 'a' then writeln('ge') else writeln('lt');
  if 'a' = 'a' then writeln('eq') else writeln('ne');
  if 'a' <> 'b' then writeln('ne') else writeln('eq');
end.
