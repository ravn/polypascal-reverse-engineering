program eoftest;
{$R-}
var
  f: text;
  s: string[10];
begin
  assign(f, 'in.txt');
  reset(f);
  writeln(eof(f));
  readln(f, s);
  writeln(eof(f));
  close(f);
end.
