program ptr2;
{$R-}
var
  p: ^integer;
  x: integer;
begin
  p := ptr(1234);
  writeln(ord(p));
  writeln(addr(x));
end.
