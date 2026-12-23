program flgv;
{$V+}
type
  shortstr = string[5];
procedure show(var s: shortstr);
begin
  writeln(s);
end;
var
  big: string[10];
begin
  big := 'hello';
  show(big);
end.
