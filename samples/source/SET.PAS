program setdemo;
type
  charsets = set of 'a'..'z';
  intsets = set of 0..31;
var
  s : charsets;
  t : intsets;
begin
  s := ['a', 'c', 'z'];
  t := [1, 3, 31];
  writeln('a' in s);
  writeln('b' in s);
  writeln(3 in t);
  writeln(2 in t)
end.
