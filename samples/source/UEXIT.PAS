PROGRAM uexit; {$U+}
VAR i: integer;
PROCEDURE pa;
BEGIN
  writeln(1);
END;
PROCEDURE pb;
BEGIN
  i := 2;
END;
PROCEDURE pc;
BEGIN
  pa;
END;
PROCEDURE pd;
BEGIN
  i := 3;
  writeln(4);
END;
BEGIN
  pa;
  pb;
  pc;
  pd;
END.
