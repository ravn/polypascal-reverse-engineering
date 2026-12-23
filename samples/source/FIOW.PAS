program fiow;
var
  f : text;
begin
  assign(f, 'TEST.TXT');
  rewrite(f);
  writeln(f, 'hello');
  writeln(f, 42);
  close(f)
end.
