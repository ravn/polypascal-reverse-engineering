program flgi;
{$I-}
var
  f: text;
begin
  assign(f, 'test.txt');
  rewrite(f);
  writeln(f, 'hello');
  close(f);
end.
