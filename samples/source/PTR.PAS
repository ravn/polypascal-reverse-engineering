program ptrdemo;
type
  pint = ^integer;
var
  p, q, m : pint;
begin
  new(p);
  p^ := 42;
  writeln(p^);
  mark(m);
  new(q);
  q^ := 7;
  writeln(q^);
  release(m)
end.
