program untseek;
{$R-}
var
  f: file;
  buf: array[1..4] of byte;
  n: integer;
begin
  assign(f, 'us.dat');
  rewrite(f);
  buf[1] := 10; buf[2] := 20; buf[3] := 30; buf[4] := 40;
  blockwrite(f, buf, 4, n);
  close(f);
  reset(f);
  seek(f, 1);
  blockread(f, buf, 4, n);
  writeln(buf[1]);
  close(f);
end.
