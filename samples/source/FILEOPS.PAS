program fileops;
{$R-}
var
  f: file of integer;
  i: integer;
begin
  assign(f, 'ops.dat');
  rewrite(f);
  i := 10; write(f, i);
  i := 20; write(f, i);
  i := 30; write(f, i);
  close(f);
  reset(f);
  writeln(length(f));
  seek(f, 1);
  read(f, i);
  writeln(i);
  close(f);
  erase(f);
  writeln('ok');
end.
