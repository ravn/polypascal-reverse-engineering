program eofdbg;
{$R-}
var
  f: text;
  s: string[10];
begin
  assign(f, 'in.txt');
  reset(f);
  if eof(f) then writeln('yes') else writeln('no');
  readln(f, s);
  if eof(f) then writeln('yes') else writeln('no');
  close(f);
end.
