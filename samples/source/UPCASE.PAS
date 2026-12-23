program upcase;
{$R-}
var
  s: string[10];
begin
  s := 'hello';
  upcase(s);
  writeln(s);
end.
