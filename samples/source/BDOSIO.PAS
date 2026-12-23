program bdosio;
{$R-}
var
  d: integer;
begin
  bdos(2, 65);
  writeln;
  d := bdos(25);
  writeln(d);
end.
