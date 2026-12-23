program recvar;
type
  shape = record
    case kind : char of
      'c' : (radius : integer);
      'r' : (width, height : integer)
  end;
var
  s : shape;
begin
  s.kind := 'c';
  s.radius := 7;
  writeln(s.radius)
end.
