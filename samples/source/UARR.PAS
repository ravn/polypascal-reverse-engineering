PROGRAM uarr; {$U+}
CONST
  rwords: ARRAY[1..3] OF STRING[9] = ('LABEL','ELSE','CASE');
VAR i: integer;
BEGIN
  FOR i := 1 TO 3 DO writeln(rwords[i]);
END.
