program eoln1;
{$R-}
var
  f: text;
  s: string[10];
begin
  assign(f, 'fl.txt');
  reset(f);
  if eoln(f) then writeln('eoln') else writeln('not');
  readln(f, s);
  writeln(s);
  close(f);
end.
