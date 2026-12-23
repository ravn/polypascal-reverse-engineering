PROGRAM uheap; {$U+}
VAR p: ^integer;
BEGIN
  new(p);
  p^ := 42;
  writeln(p^);
END.
