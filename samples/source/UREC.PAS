PROGRAM urec; {$U+}
TYPE
  nodeptr = ^node;
  node = RECORD
    id: ^integer;
    next: nodeptr;
  END;
VAR r: nodeptr;
BEGIN
  new(r);
  writeln('ok');
END.
