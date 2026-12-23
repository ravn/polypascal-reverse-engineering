program iores2;
{$R-}
var
  f: text;
begin
  assign(f, 'nosuch.txt');
  {$I-} reset(f) {$I+};
  if iores > 0 then writeln('err') else writeln('ok');
end.
