program funcdemo;
function double(x : integer) : integer;
begin
  double := x * 2
end;
var
  r : integer;
begin
  r := double(21);
  writeln(r)
end.
