program procparams;
var
  g : integer;
procedure showinc(a : integer; var b : integer);
begin
  writeln(a);
  b := b + 1
end;
begin
  g := 5;
  showinc(10, g);
  writeln(g)
end.
