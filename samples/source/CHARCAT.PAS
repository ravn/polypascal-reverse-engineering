program charcat;
{$R-}
var
  s: string[10];
  c: char;
begin
  c := 'y';
  s := 'x' + c;
  writeln(s);
  s := c + 'z';
  writeln(s);
end.
