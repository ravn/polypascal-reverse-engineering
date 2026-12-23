program ovldemo;
var
  i : integer;
overlay procedure p1;
begin
  writeln('overlay')
end;
begin
  writeln('main');
  p1;
  writeln('done')
end.
