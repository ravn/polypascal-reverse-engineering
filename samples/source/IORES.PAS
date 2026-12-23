program iores;
{$R-}
var
  f: text;
  s: string[10];
begin
  assign(f, 'in.txt');
  reset(f);
  readln(f, s);
  if iores > 0 then writeln('err') else writeln('ok');
  close(f);
end.
