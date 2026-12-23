program valreal;
{$R-}
var
  r: real;
  e: integer;
begin
  val('2.5', r, e);
  writeln(r);
  writeln(e);
end.
