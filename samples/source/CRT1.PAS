program crt1;
{$R-}
begin
  gotoxy(10, 5);
  writeln('X');
  if keypress then writeln('key') else writeln('nokey');
end.
