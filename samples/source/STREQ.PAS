program streql;
{$R-}
var
  a, b: string[10];
begin
  a := 'hello'; b := 'hello';
  if a = b then writeln('eq') else writeln('ne');
  b := 'world';
  if a = b then writeln('eq') else writeln('ne');
  if a <> b then writeln('ne') else writeln('eq');
end.
