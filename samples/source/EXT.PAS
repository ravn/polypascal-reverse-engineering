program extdemo;
var
  x : integer;
procedure extproc(a, b : integer); EXTERNAL $F000;
function extfunc : integer; EXTERNAL $F003;
begin
  extproc(1, 2);
  x := extfunc;
  writeln(x)
end.
