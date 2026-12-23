program attinc2;
{$R-}
type
  keystr = string[8];
procedure pa(VAR p);
var
  pkey: keystr AT p;
begin
  pkey := 'abc';
end;
procedure pb(VAR p);
var
  pkey: keystr AT p;
begin
  pkey := 'def';
end;
begin
  writeln('ok');
end.
