program ren1;
{$R-}
var
  f: text;
begin
  assign(f, 'fl.txt');
  reset(f);
  close(f);
  rename(f, 'fl2.txt');
  writeln('ok');
end.
