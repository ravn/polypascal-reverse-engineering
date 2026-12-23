program txtseek;
{$R-}
var
  f: text;
  i: integer;
begin
  assign(f, 'ts.txt');
  rewrite(f);
  writeln(f, 'aaa');
  writeln(f, 'bbb');
  close(f);
  reset(f);
  seek(f, 1);
  readln(f, i);
  writeln(i);
  close(f);
end.
