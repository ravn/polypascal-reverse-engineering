PROGRAM unest; {$U+}
PROCEDURE outer;
PROCEDURE inner;
BEGIN
  writeln('inner');
END;
BEGIN
  inner;
END;
BEGIN
  outer;
END.
