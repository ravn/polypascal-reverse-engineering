program flush1;
{$R-}
var
  f: file of integer;
  i: integer;
begin
  assign(f, 'fl.dat');
  rewrite(f);
  i := 42; write(f, i);
  flush(f);
  close(f);
  writeln('ok');
end.
