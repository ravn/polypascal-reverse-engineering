PROGRAM uidir; {$U+}
VAR f: text; s: string[20];
BEGIN
  assign(f, 'x.txt'); {$I-} reset(f) {$I+};
  writeln('ok');
END.
