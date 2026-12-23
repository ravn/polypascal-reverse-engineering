PROGRAM utest; {$U+}
VAR i,j: integer;
PROCEDURE p;
BEGIN
  i := 1;
  IF i = 1 THEN j := 2;
  WHILE i < 3 DO i := i + 1;
  REPEAT i := i - 1; UNTIL i = 1;
  FOR j := 1 TO 2 DO i := i + 1;
END;
BEGIN
  p;
  writeln(i);
END.
