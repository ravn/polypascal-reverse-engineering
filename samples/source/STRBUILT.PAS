program strbuilt;
{$R-}
var
  s, t: string[20];
  i, e: integer;
  r: real;
begin
  s := 'hello world';
  i := pos('world', s);
  writeln(i);
  writeln(len(s));
  writeln(copy(s, 7, 5));
  val('42', i, e);
  writeln(i);
  t := 'foo' + 'bar';
  writeln(t);
  delete(s, 6, 6);
  writeln(s);
  insert('X', s, 1);
  writeln(s);
end.
