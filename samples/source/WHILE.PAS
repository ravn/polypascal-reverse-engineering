program whiledemo;
var
  i : integer;
begin
  i := 1;
  while i <= 5 do
  begin
    writeln(i);
    i := i + 1
  end;
  i := 10;
  repeat
    writeln(i);
    i := i - 1
  until i < 8
end.
