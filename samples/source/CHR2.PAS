program chr2;
{$R-}
var
  c: char;
begin
  c := chr(ord('a') + 1);
  writeln(c);
  c := chr(65);
  writeln(c);
end.
