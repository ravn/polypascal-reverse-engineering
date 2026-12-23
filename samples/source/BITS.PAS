program bitdemo;
var
  x, y : integer;
begin
  x := 3;
  y := x shl 2;
  writeln(y);
  writeln(x shr 1);
  writeln(odd(x));
  writeln(not true)
end.
