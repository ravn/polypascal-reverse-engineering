program bitlogic;
{$R-}
var
  x, y: integer;
begin
  x := $FF00;
  y := $0F0F;
  writeln(x and y);
  writeln(x or y);
  writeln(x exor y);
  writeln($1234 and $FF00);
  writeln($1234 exor $FFFF);
end.
