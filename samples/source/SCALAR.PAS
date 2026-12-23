program scalar;
{$R-}
var
  i: integer;
  c: char;
  b: boolean;
begin
  i := pred(5); writeln(i);
  i := succ(5); writeln(i);
  c := pred('b'); writeln(c);
  c := succ('b'); writeln(c);
  b := pred(TRUE); writeln(b);
  b := succ(FALSE); writeln(b);
  i := hi($1234); writeln(i);
  i := lo($1234); writeln(i);
  i := swap($1234); writeln(i);
  i := abs(-5); writeln(i);
  i := sqr(5); writeln(i);
end.
