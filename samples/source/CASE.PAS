program casedemo;
var
  x, i : integer;
begin
  x := 2;
  case x of
    1: i := 10;
    2: i := 20;
    3: i := 30;
    otherwise i := 99
  end;
  writeln(i)
end.
