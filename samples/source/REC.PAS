program recdemo;
type
  person = record
    age : integer;
    score : integer
  end;
var
  p : person;
begin
  p.age := 30;
  p.score := 42;
  writeln(p.age);
  writeln(p.score)
end.
