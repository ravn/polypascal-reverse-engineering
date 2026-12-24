program biuexe;
var
  f: file;
  i: integer;
begin
  assign(f, 'X.COM');
  {$I-} execute(f) {$I+};
  i := iores;
  writeln(i);
end.
