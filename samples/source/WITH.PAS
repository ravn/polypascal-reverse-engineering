program withdemo;
type
  rec = record
    a, b : integer
  end;
var
  r : rec;
begin
  with r do
    begin
      a := 1;
      b := 2
    end;
  writeln(r.a);
  writeln(r.b)
end.
