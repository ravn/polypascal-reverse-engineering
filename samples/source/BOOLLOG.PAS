program boolog;
var
  b1, b2: boolean;
begin
  b1 := false;
  b2 := true;
  writeln(b1 and b2);
  writeln(b1 or b2);
  writeln(b1 exor b2);
  writeln(b1 < b2);
  writeln(b1 = b2);
  writeln(b2 >= b1)
end.
