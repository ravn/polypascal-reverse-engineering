PROGRAM uif; {$U+}
VAR i: integer;
BEGIN
  IF memavail > 0 THEN i := 1 ELSE i := 2;
  writeln(i);
END.
