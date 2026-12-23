program exitt;
{$R-}
procedure p;
begin
  writeln('before');
  exit;
  writeln('after');
end;
begin
  p;
  writeln('done');
end.
