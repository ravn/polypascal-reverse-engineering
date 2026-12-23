PROGRAM uexit2; {$U+}
PROCEDURE pa;
BEGIN
  writeln(1);
END;
PROCEDURE pe;
BEGIN
  IF TRUE THEN pa;
END;
BEGIN
  pe;
END.
