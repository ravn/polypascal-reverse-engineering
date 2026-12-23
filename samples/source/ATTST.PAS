program attest;
{$R-}
type
  keystr = string[8];
procedure nextkey(VAR idx: integer; VAR p);
var
  pkey: keystr AT p;
begin
  pkey := 'abc';
end;
begin
  writeln('ok');
end.
