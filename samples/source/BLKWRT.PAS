program blkwrt;
{$R-}
var
  f: file;
  buf: array[1..4] of byte;
  n: integer;
begin
  buf[1] := 65; buf[2] := 66; buf[3] := 67; buf[4] := 68;
  assign(f, 'bw.dat');
  rewrite(f);
  blockwrite(f, buf, 4, n);
  writeln(n);
  close(f);
  reset(f);
  blockread(f, buf, 4, n);
  writeln(n);
  close(f);
end.
