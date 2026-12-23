program fio;
var
  f : text;
  s : string[20];
  i : integer;
begin
  assign(f, 'TEST.TXT');
  reset(f);
  readln(f, s);
  readln(f, i);
  writeln(s);
  writeln(i);
  close(f)
end.
