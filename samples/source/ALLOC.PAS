program alloc;
{$R-}
type
  iptr = ^integer;
var
  p: iptr;
  n: integer;
begin
  allocate(p, 3);
  p^ := 11;
  writeln(p^);
  mark(p);
  allocate(p, 2);
  p^ := 22;
  writeln(p^);
  release(p);
  writeln(p^);
end.
