PROGRAM qsort; {$R-}

TYPE
  t_831C = ARRAY[1..1000] OF integer;

VAR
  data: t_831C;
  i: integer;

PROCEDURE quicksort(VAR a: t_831C; lo: integer; hi: integer);

  PROCEDURE sort(l: integer; r: integer);
  VAR
    i: integer;
    j: integer;
    x: integer;
    y: integer;
    BEGIN
      i := l;
      j := r;
      x := a[(l + r) DIV 2];
      REPEAT
        WHILE a[i] < x DO
        BEGIN
          i := i + 1;
        END;
        WHILE x < a[j] DO
        BEGIN
          j := j - 1;
        END;
        IF i <= j THEN
        BEGIN
          y := a[i];
          a[i] := a[j];
          a[j] := y;
          i := i + 1;
          j := j - 1;
        END;
      UNTIL i > j;
      IF l < j THEN
      BEGIN
        sort(l, j);
      END;
      IF i < r THEN
      BEGIN
        sort(i, r);
      END;
    END;
BEGIN
  sort(lo, hi);
END;

BEGIN
  write('Now generating 1000 random numbers...');
  FOR i := 1 TO 1000 DO
  BEGIN
    data[i] := random(30000);
  END;
  writeln;
  write('Now sorting random numbers...');
  quicksort(data, 1, 1000);
  writeln;
  FOR i := 1 TO 1000 DO
  BEGIN
    write(data[i]:8);
  END;
END.
