program typedf;
{$R-}
var
  f: file of integer;
  x: integer;
begin
  assign(f, 'typed.dat');
  rewrite(f);
  x := 10; write(f, x);
  x := 20; write(f, x);
  x := 30; write(f, x);
  close(f);
  reset(f);
  while not eof(f) do begin
    read(f, x);
    writeln(x);
  end;
  close(f);
end.
