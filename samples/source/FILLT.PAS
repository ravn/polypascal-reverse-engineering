program fillt;
{$R-}
var
  s: string[10];
begin
  s := 'hello';
  fill(s, 5, 'X');
  writeln(s);
end.
