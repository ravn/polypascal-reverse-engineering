PROGRAM ufn; {$U+}
FUNCTION sq(x: integer): integer;
BEGIN
  sq := x * x;
END;
BEGIN
  writeln(sq(5));
END.
