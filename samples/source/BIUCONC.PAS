program biuconc;
var
  s: string[20];
begin
  s := concat('foo', 'bar', 'baz');
  writeln(s, ' ', len(s));
  writeln(concat('x'));
end.
