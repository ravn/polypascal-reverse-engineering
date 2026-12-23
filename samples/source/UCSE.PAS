PROGRAM ucse; {$U+}
VAR i: integer;
BEGIN
  CASE i OF
    1: writeln('one');
    2: writeln('two');
  OTHERWISE
    writeln('other');
  END;
END.
