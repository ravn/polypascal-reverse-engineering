PROGRAM inchost2; {$A+,R-,S+}

TYPE
  str_3 = STRING[3];
  str_4 = STRING[4];
  str_5 = STRING[5];
  str_8 = STRING[8];
  str_12 = STRING[12];
  str_24 = STRING[24];
  str_48 = STRING[48];
  r_14ptr = ^r_14;
  r_368ptr = ^r_368;
  r_14 = RECORD
    pad_1: ARRAY[1..1] OF byte;
    f1: str_12;
  END;
  r_368 = RECORD
    pad_64: ARRAY[1..64] OF byte;
    f64: byte;
    f65: byte;
    f66: str_8;
    f75: str_4;
    f80: str_4;
    f85: byte;
    f86: byte;
    f87: byte;
    f88: str_8;
    f97: str_8;
    f106: str_8;
    f115: str_8;
    f124: str_8;
    f133: str_8;
    f142: str_8;
    f151: str_8;
    f160: str_8;
    f169: str_8;
    f178: str_8;
    f187: str_8;
    f196: str_8;
    f205: str_8;
    pad_366: ARRAY[1..152] OF byte;
    f366: ARRAY[1..2] OF byte;
  END;
  arr_42EAptr = ^arr_42EA;
  arr_42EA = RECORD
    pad_1: ARRAY[1..1] OF byte;
    f1: boolean;
  END;
  arr_F53Cptr = ^arr_F53C;
  arr_F53C = RECORD
    f0: byte;
    f1: str_12;
  END;
  charset = SET OF char;

VAR
  v_F9D4: r_368;
  v_F9B0: ARRAY[1..18] OF integer;
  v_F997: str_24;
  v_F96B: ARRAY[1..22] OF integer;
  v_F966: str_4;
  v_F95C: ARRAY[1..5] OF integer;
  v_F95A: integer;
  v_F8A6: ARRAY[1..90] OF integer;
  v_F8A1: str_4;
  v_F8A0: char;
  v_F54A: ARRAY[1..427] OF integer;
  a_F53C: ARRAY[1..1] OF arr_F53C;
  v_F49D: ARRAY[1..79] OF integer;
  v_F490: str_12;
  v_00EF: boolean;
  v_00CA: text;

PROCEDURE proc_1F1E(v_F9D2: integer);
VAR
  v_F9C8: integer;
BEGIN
  FOR v_F9C8 := 1 TO v_F9D2 DO
  BEGIN
    write(' ');
  END;
END;

FUNCTION proc_1F64(v_F9C1: integer; v_F9BF: integer): str_4;
CONST
  c_1F54: ARRAY[0..15] OF char = '0123456789ABCDEF';
VAR
  v_F9B5: integer;
  v_F9B0: str_4;
BEGIN
  v_F9B0[0] := chr(v_F9BF);
  FOR v_F9B5 := v_F9BF DOWNTO 1 DO
  BEGIN
    v_F9B0[v_F9B5] := c_1F54[v_F9C1 AND 15];
    v_F9C1 := v_F9C1 SHR 4;
  END;
  proc_1F64 := v_F9B0;
END;

FUNCTION proc_1FE8(v_F98E: str_8): str_24;
VAR
  v_F984: integer;
  v_F96B: str_24;
BEGIN
  IF v_F98E = '' THEN
  BEGIN
    v_F997 := 'Unconfigured';
  END ELSE
  BEGIN
    v_F96B := '';
    FOR v_F984 := 1 TO len(v_F98E) DO
    BEGIN
      v_F96B := ((v_F96B + proc_1F64(ord(v_F98E[v_F984]), 2)) + ' ');
    END;
    v_F997 := copy(v_F96B, 1, (len(v_F96B) - 1));
  END;
END;

FUNCTION proc_20B1(v_F964: integer): str_4;
BEGIN
  IF v_F964 <> 0 THEN
  BEGIN
    v_F966 := 'YES';
  END ELSE
  BEGIN
    v_F966 := 'NO';
  END;
END;

FUNCTION proc_20F4(v_F958: integer; v_F956: integer): integer;
VAR
  v_F94C: integer;
  v_F94A: integer;
  v_F949: boolean;
  v_F943: str_5;
BEGIN
  REPEAT
    read(v_F943);
    IF v_F943 = '' THEN
    BEGIN
      v_F949 := FALSE;
    END ELSE
    BEGIN
      val(v_F943, v_F94C, v_F94A);
      v_F949 := ((v_F94A = 0) AND (v_F94C >= v_F958)) AND (v_F94C <= v_F956);
    END;
    IF NOT (v_F949) THEN
    BEGIN
      proc_1F1E(len(v_F943));
    END;
  UNTIL v_F949;
  writeln;
END;

FUNCTION proc_21B2(v_F938: integer): str_8;
VAR
  v_F92E: integer;
  v_F92C: integer;
  v_F92A: integer;
  v_F928: integer;
  v_F927: boolean;
  v_F91E: str_8;
  v_F905: str_24;
BEGIN
  REPEAT
    buflen := (v_F938 * 3) - 1;
    read(v_F905);
    v_F905 := (v_F905 + chr(13));
    v_F927 := FALSE;
    v_F928 := 1;
    v_F92A := 0;
    REPEAT
      WHILE v_F905[v_F928] = ' ' DO
      BEGIN
        v_F928 := succ(v_F928);
      END;
      IF v_F905[v_F928] = chr(13) THEN
      BEGIN
        v_F92C := 0;
      END ELSE
      BEGIN
        WHILE (NOT (v_F905[v_F928] IN [' ', chr(13)])) DO
        BEGIN
          v_F928 := succ(v_F928);
        END;
        val(('$' + copy(v_F905, v_F92C, v_F928 - v_F92C)), v_F92E, v_F92C);
        v_F92A := succ(v_F92A);
        v_F91E[v_F92A] := chr(v_F92E);
      END;
    UNTIL (v_F905[v_F928] = chr(13)) OR (v_F92C <> 0);
    IF v_F92C <> 0 THEN
    BEGIN
      proc_1F1E((len(v_F905) - 1));
    END;
  UNTIL v_F92C = 0;
  v_F91E[0] := chr(v_F92A);
  writeln;
  proc_21B2 := v_F91E;
END;

FUNCTION proc_235D(v_F8D3: str_24): str_24;
VAR
  v_F8C9: integer;
  v_F8B0: str_24;
BEGIN
  v_F8B0 := '';
  FOR v_F8C9 := 1 TO len(v_F8D3) DO
  BEGIN
    IF (v_F8D3[v_F8C9] >= 'a') AND (v_F8D3[v_F8C9] <= 'z') THEN
    BEGIN
      v_F8B0 := (v_F8B0 + chr(ord(v_F8D3[v_F8C9]) - 32));
    END ELSE
    BEGIN
      v_F8B0 := (v_F8B0 + v_F8D3[v_F8C9]);
    END;
  END;
  proc_235D := v_F8B0;
END;

FUNCTION proc_2431: integer;
VAR
  v_F8AE: integer;
BEGIN
  REPEAT
    read(v_F8A1);
    v_F8A1 := proc_235D(v_F8A1);
    IF (v_F8A1 <> 'YES') AND (v_F8A1 <> 'NO') THEN
    BEGIN
      proc_1F1E(len(v_F8A1));
    END;
  UNTIL (v_F8A1 = 'YES') OR (v_F8A1 = 'NO');
  IF v_F8A1 = 'YES' THEN
  BEGIN
    v_F8AE := 255;
  END ELSE
  BEGIN
    v_F8AE := 0;
  END;
  writeln;
END;

FUNCTION proc_24E7(v_F86F: str_48; v_F84F: charset): char;
VAR
  v_F846: char;
BEGIN
  write(v_F86F, ': ');
  REPEAT
    read(v_00CA, v_F846);
    IF (v_F846 >= 'a') AND (v_F846 <= 'z') THEN
    BEGIN
      v_F846 := chr(ord(v_F846) - 32);
    END;
  UNTIL v_F846 IN v_F84F;
  IF v_F846 = chr(13) THEN
  BEGIN
    proc_1F1E((len(v_F86F) + 2));
  END ELSE
  BEGIN
    writeln(v_F846);
    writeln;
  END;
  v_F8A0 := v_F846;
END;

PROCEDURE proc_25C1;
VAR
  v_F83D: char;
BEGIN
  write('Press RETURN...');
  REPEAT
    read(v_00CA, v_F83D);
  UNTIL v_F83D = chr(13);
  proc_1F1E(15);
END;

PROCEDURE proc_38B4;
VAR
  v_F835: r_368ptr;
  v_F833: integer;
  v_F832: char;
  v_F831: char;
  v_F830: char;
  v_F82F: char;

  PROCEDURE proc_2934;
    BEGIN
      writeln('All  fields  on this submenu must be filled in for PolyPascal  to');
      writeln('operate correctly.');
      writeln;
      writeln('SCREEN WIDTH.  This  field defines the number of  characters  per');
      writeln('line  on your video display.  If the display scrolls when writing');
      writeln('to the bottom right character position,  then specify the  screen');
      writeln('width less one.');
      writeln;
      writeln('SCREEN HEIGHT.  This  field defines the number of lines  on  your');
      writeln('video display. Always specify the exact value.');
      writeln;
      writeln('Character  sequences are entered as sequences of hex values  bet-');
      writeln('ween  00 and FF.  Each hex value must be separated from the  sur-');
      writeln('rounding ones by at least one blank.  To enter an empty sequence,');
      writeln('simply enter a blank line.');
      writeln;
      writeln('GOTOXY LEAD-IN SEQUENCE. The character sequence sent prior to the');
      writeln('coordinates. The maximum length is 8.');
      writeln;
      proc_25C1;
      writeln('GOTOXY SEPARATOR SEQUENCE.  The character sequence  sent  between');
      writeln('the coordinates. The maximum length is 4.');
      writeln;
      writeln('GOTOXY TERMINATOR SEQUENCE. The character sequence sent after the');
      writeln('coordinates. The maximum length is 4.');
      writeln;
      writeln('LINE BEFORE COLUMN. This field should be set to YES if your video');
      writeln('display  requires  the line coordinate (Y) to be sent before  the');
      writeln('column coordinate (X). Otherwise it should be set to NO.');
      writeln;
      writeln('COORDINATE OFFSET.  This field defines the value (in decimal)  to');
      writeln('be  added to the coordinates before they are transmitted.  If the');
      writeln('coordinate format (see below) is 0,  then 32 is normally used. If');
      writeln('the coordinate format is 2 or 3, then 0 or 1 is normally used.');
      writeln;
      writeln('COORDINATE FORMAT.  A value of 0 in this field indicates that the');
      writeln('coordinates  are  to be transmitted as single bytes using  binary');
      writeln('format.  Other values (2 or 3) indicate that the coordinates  are');
      writeln('to  be transmitted as decimal character strings of 2 or 3 charac-');
      writeln('ters.');
      writeln;
      proc_25C1;
    END;

  PROCEDURE proc_3186;
    BEGIN
      writeln('CLRHOM SEQUENCE.  The  function sequence which clears the  screen');
      writeln('and returns the cursor to the top left corner.  The maximum is 8.');
      writeln('This  function sequence must be specified for PolyPascal to  ope-');
      writeln('rate correctly.');
      writeln;
      writeln('All of the following function sequences are optional. The maximum');
      writeln('length is 8 for all sequences.');
      writeln;
      writeln('CLREOS SEQUENCE. The function sequence which clears all character');
      writeln('positions from the cursor to the end of the screen.');
      writeln;
      writeln('CLREOL SEQUENCE. The function sequence which clears all character');
      writeln('positions from the cursor to the end of the current line.');
      writeln;
      writeln('INSLIN SEQUENCE.  The function sequence which scrolls the current');
      writeln('line, and all lines below it, down, and clears the current line.');
      writeln;
      writeln('DELLIN SEQUENCE.  The function sequence which deletes the current');
      writeln('line,  and  scrolls up all lines below it,  with a blank line ap-');
      writeln('pearing at the bottom. The maximum length is 8.');
      writeln;
      proc_25C1;
    END;

  PROCEDURE proc_35D4;
    BEGIN
      writeln('All of the following function sequences are optional. The maximum');
      writeln('length is 8 for all sequences.');
      writeln;
      writeln('RVSON SEQUENCE. Turns on reverse video.');
      writeln;
      writeln('RVSOFF SEQUENCE. Turns off reverse video.');
      writeln;
      writeln('INTON SEQUENCE. Turns on increased/decreased intensity.');
      writeln;
      writeln('INTOFF SEQUENCE. Turns off increased/decreased intensity.');
      writeln;
      writeln('ULNON SEQUENCE. Turns on underlining.');
      writeln;
      writeln('ULNOFF SEQUENCE. Turns off underlining.');
      writeln;
      writeln('BLKON SEQUENCE. Turns on character blink.');
      writeln;
      writeln('BLKOFF SEQUENCE. Turns off character blink.');
      writeln;
      writeln('ALLOFF SEQUENCE. Turns off all character attributes.');
      writeln;
      proc_25C1;
    END;
BEGIN
  v_F833 := 1;
  v_F835 := ptr(addr(v_F9D4));
  REPEAT
    writeln('CRT CONFIGURATION TABLE (SECTION ', v_F833, '):');
    writeln;
    CASE v_F833 OF
      1:
      BEGIN
      writeln('A. Screen width (in characters)...: ', v_F835^.f64);
      writeln('B. Screen height (in lines).......: ', v_F835^.f65);
      writeln('C. GOTOXY lead-in sequence........: ', proc_1FE8(v_F835^.f66));
      writeln('D. GOTOXY separator sequence......: ', proc_1FE8(v_F835^.f75));
      writeln('E. GOTOXY terminator sequence.....: ', proc_1FE8(v_F835^.f80));
      writeln('F. Line before column (YES/NO)....: ', proc_20B1(255 - v_F835^.f85));
      writeln('G. Coordinate offset..............: ', v_F835^.f86);
      writeln('H. Coordinate format (0/2/3)......: ', v_F835^.f87);
      v_F831 := 'H';
      END;
      2:
      BEGIN
      writeln('A. CLRHOM sequence................: ', proc_1FE8(v_F835^.f88));
      writeln('B. CLREOS sequence................: ', proc_1FE8(v_F835^.f97));
      writeln('C. CLREOL sequence................: ', proc_1FE8(v_F835^.f106));
      writeln('D. INSLIN sequence................: ', proc_1FE8(v_F835^.f115));
      writeln('E. DELLIN sequence................: ', proc_1FE8(v_F835^.f124));
      v_F831 := 'E';
      END;
      3:
      BEGIN
      writeln('A. RVSON sequence.................: ', proc_1FE8(v_F835^.f133));
      writeln('B. RVSOFF sequence................: ', proc_1FE8(v_F835^.f142));
      writeln('C. INTON sequence.................: ', proc_1FE8(v_F835^.f151));
      writeln('D. INTOFF sequence................: ', proc_1FE8(v_F835^.f160));
      writeln('E. ULNON sequence.................: ', proc_1FE8(v_F835^.f169));
      writeln('F. ULNOFF sequence................: ', proc_1FE8(v_F835^.f178));
      writeln('G. BLKON sequence.................: ', proc_1FE8(v_F835^.f187));
      writeln('H. BLKOFF sequence................: ', proc_1FE8(v_F835^.f196));
      writeln('I. ALLOFF sequence................: ', proc_1FE8(v_F835^.f205));
      v_F831 := 'I';
      END;
    END;
    writeln;
    writeln('Press RETURN to view more');
    writeln;
    v_F832 := proc_24E7((('Edit(A-' + v_F831) + '), All(Z), Exit(X), Help(Y)'), ['A'..v_F831, 'Z', 'X', 'Y', chr(13)]);
    IF v_F832 = chr(13) THEN
    BEGIN
      IF v_F833 = 3 THEN
      BEGIN
        v_F833 := 1;
      END ELSE
      BEGIN
        v_F833 := v_F833 + 1;
      END;
    END ELSE
    BEGIN
      IF v_F832 = 'Z' THEN
      BEGIN
        v_F830 := 'A';
        v_F82F := v_F831;
      END ELSE
      BEGIN
        v_F830 := v_F832;
        v_F82F := v_F832;
      END;
      FOR v_F832 := v_F830 TO v_F82F DO
      BEGIN
        CASE v_F833 OF
          1:
          BEGIN
          CASE v_F832 OF
            'A':
            BEGIN
            write('A. Screen width (in characters)...: ');
            v_F9D4.f64 := proc_20F4(40, 255);
            END;
            'B':
            BEGIN
            write('B. Screen height (in lines).......: ');
            v_F9D4.f65 := proc_20F4(8, 255);
            END;
            'C':
            BEGIN
            write('C. GOTOXY lead-in sequence........: ');
            v_F9D4.f66 := proc_21B2(8);
            END;
            'D':
            BEGIN
            write('D. GOTOXY separator sequence......: ');
            v_F9D4.f75 := proc_21B2(4);
            END;
            'E':
            BEGIN
            write('E. GOTOXY terminator sequence.....: ');
            v_F9D4.f80 := proc_21B2(4);
            END;
            'F':
            BEGIN
            write('F. Line before column (YES/NO)....: ');
            v_F9D4.f85 := (255 - proc_2431);
            END;
            'G':
            BEGIN
            write('G. Coordinate offset..............: ');
            v_F9D4.f86 := proc_20F4(0, 255);
            END;
            'H':
            BEGIN
            write('H. Coordinate format (0/2/3)......: ');
            v_F9D4.f87 := proc_20F4(0, 3);
            END;
            'Y':
            proc_2934;
          END;
          END;
          2:
          BEGIN
          CASE v_F832 OF
            'A':
            BEGIN
            write('A. CLRHOM sequence................: ');
            v_F9D4.f88 := proc_21B2(8);
            END;
            'B':
            BEGIN
            write('B. CLREOS sequence................: ');
            v_F9D4.f97 := proc_21B2(8);
            END;
            'C':
            BEGIN
            write('C. CLREOL sequence................: ');
            v_F9D4.f106 := proc_21B2(8);
            END;
            'D':
            BEGIN
            write('D. INSLIN sequence................: ');
            v_F9D4.f115 := proc_21B2(8);
            END;
            'E':
            BEGIN
            write('E. DELLIN sequence................: ');
            v_F9D4.f124 := proc_21B2(8);
            END;
            'Y':
            proc_3186;
          END;
          END;
          3:
          BEGIN
          CASE v_F832 OF
            'A':
            BEGIN
            write('A. RVSON sequence.................: ');
            v_F9D4.f133 := proc_21B2(8);
            END;
            'B':
            BEGIN
            write('B. RVSOFF sequence................: ');
            v_F9D4.f142 := proc_21B2(8);
            END;
            'C':
            BEGIN
            write('C. INTON sequence.................: ');
            v_F9D4.f151 := proc_21B2(8);
            END;
            'D':
            BEGIN
            write('D. INTOFF sequence................: ');
            v_F9D4.f160 := proc_21B2(8);
            END;
            'E':
            BEGIN
            write('E. ULNON sequence.................: ');
            v_F9D4.f169 := proc_21B2(8);
            END;
            'F':
            BEGIN
            write('F. ULNOFF sequence................: ');
            v_F9D4.f178 := proc_21B2(8);
            END;
            'G':
            BEGIN
            write('G. BLKON sequence.................: ');
            v_F9D4.f187 := proc_21B2(8);
            END;
            'H':
            BEGIN
            write('H. BLKOFF sequence................: ');
            v_F9D4.f196 := proc_21B2(8);
            END;
            'I':
            BEGIN
            write('I. ALLOFF sequence................: ');
            v_F9D4.f205 := proc_21B2(8);
            END;
            'Y':
            proc_35D4;
          END;
          END;
        END;
      END;
      IF v_F832 IN ['A'..v_F831] THEN
      BEGIN
        writeln;
      END;
    END;
  UNTIL v_F832 = 'X';
END;

PROCEDURE proc_4E30;
TYPE
  t_42EA = ARRAY[1..42] OF STRING[2];
CONST
  c_42EA: t_42EA = ('^J','^S','^D','^A','^F','^Q^S','^Q^D','^E','^X','^Q^E',
    '^Q^X','^R','^C','^Q^R','^Q^C','^H','^G','^Q^H','^Q^Y','^T','^Y','^M',
    '^I','^N','^V','^Z','^B','^W','^Q^F','^Q^A','^L','^K^B','^K^K','^K^Y',
    '^K^C','^K^V','^K^P','^K^R','^K^W','^K^H','^K^D','^K^X');
VAR
  v_F80F: r_368ptr;
  v_F80D: integer;
  v_F80B: integer;
  v_F809: integer;
  v_F807: integer;
  v_F806: char;
  v_F805: char;
  v_F7F8: str_12;

  PROCEDURE proc_499C;
    BEGIN
      writeln('To be able to benefit fully from the special keys offered by your');
      writeln('keyboard,  PolyPascal allows you to define alternate keys to  in-');
      writeln('voke  selected editor functions.  A typical example  of alternate');
      writeln('keys is defining your  cursor arrows to do the same as ^S, ^D, ^E');
      writeln('and ^X.');
      writeln;
      writeln('To  add  an alternate key definition,  you must first select  the');
      writeln('function for which you want to create an alternative. This you do');
      writeln('by entering the standard key sequence,  i.e.  the sequence listed');
      writeln('in  the manual.  Once you have selected a function,  you will  be');
      writeln('prompted for an alternate key sequence,  to which you must answer');
      writeln('by entering the alternate sequence.  To end the alternate sequen-');
      writeln('ce, press RETURN.');
      writeln;
      writeln('Note  that it is actually possible to override the  standard  key');
      writeln('sequences.  If  you for instance define ^J to be an alternate key');
      writeln('for the ^X function,  the original ^J function will become  inac-');
      writeln('cessible unless you define an alternate sequence for it as well.');
      writeln;
      proc_25C1;
    END;

  PROCEDURE proc_44F1(v_F4B4: integer);
  VAR
    v_F809: integer;
    v_F4AA: integer;
    BEGIN
      FOR v_F4AA := (v_F4B4 + 1) TO v_F809 DO
      BEGIN
        a_F53C[v_F4AA - 1] := a_F53C[v_F4AA];
      END;
      v_F809 := v_F809 - 1;
    END;

  FUNCTION proc_4368(v_F537: char): str_3;
  VAR
    v_F538: str_3;
    BEGIN
      CASE v_F537 OF
        ' '..'~',@128..@255:
        v_F538 := '"' + v_F537 + '"';
        @8:
        v_F538 := 'BS';
        @13:
        v_F538 := 'CR';
        @27:
        v_F538 := 'ESC';
        @127:
        v_F538 := 'DEL';
        OTHERWISE
        v_F538 := '^' + chr(ord(v_F537) + 64);
      END;
    END;

  FUNCTION proc_4459(v_F4F1: str_12): str_48;
  VAR
    v_F4FE: str_48;
    v_F4E7: integer;
    v_F4B6: str_48;
    BEGIN
      v_F4B6 := '';
      FOR v_F4E7 := 1 TO len(v_F4F1) DO
      BEGIN
        v_F4B6 := ((v_F4B6 + proc_4368(v_F4F1[v_F4E7])) + ' ');
      END;
      v_F4FE := copy(v_F4B6, 1, (len(v_F4B6) - 1));
    END;

  PROCEDURE proc_455C;
  VAR
    v_F809: integer;
    v_F807: integer;
    v_F806: char;
    v_F805: char;
    v_F7F8: str_12;
    v_F538: str_3;
    v_F537: char;
    v_F4FE: str_48;
    v_F4F1: integer;
    v_F4E7: integer;
    v_F4B6: str_48;
    v_F4B4: integer;
    v_F4AA: integer;
    v_F4A0: integer;
    v_F49E: integer;
    v_F49D: char;
    BEGIN
      v_F49E := 0;
      FOR v_F4A0 := 1 TO v_F809 DO
      BEGIN
        v_F49E := (v_F49E + len(a_F53C[v_F809].f1)) + 2;
      END;
      IF (v_F809 = 50) OR (v_F49E > 240) THEN
      BEGIN
        writeln('No room for further definitions');
      END ELSE
      BEGIN
        v_00EF := FALSE;
        write('Standard: ');
        REPEAT
          read(v_00CA, v_F49D);
          v_F4A0 := 1;
          WHILE (v_F4A0 < 42) AND (v_F49D <> c_42EA[v_F4A0][1]) DO
          BEGIN
            v_F4A0 := v_F4A0 + 1;
          END;
          IF c_42EA[v_F4A0][1] = v_F49D THEN
          BEGIN
            v_F490 := v_F49D;
            write(proc_4459(v_F49D), ' ');
            v_F49E := len(proc_4459(v_F49D)) + 1;
            IF len(c_42EA[v_F4A0]) = 2 THEN
            BEGIN
              read(v_00CA, v_F49D);
              v_F490 := (v_F490 + v_F49D);
              v_F4A0 := 1;
              WHILE (v_F4A0 < 42) AND (v_F490 <> c_42EA[v_F4A0]) DO
              BEGIN
                v_F4A0 := v_F4A0 + 1;
              END;
              IF v_F490 = c_42EA[v_F4A0] THEN
              BEGIN
                v_F490 := (v_F490 + v_F49D);
                write(proc_4459(v_F49D), ' ');
                v_F49E := (v_F49E + len(proc_4459(v_F49D))) + 1;
              END ELSE
              BEGIN
                v_F490 := '';
                proc_1F1E(v_F49E);
              END;
            END;
          END ELSE
          BEGIN
            v_F490 := '';
          END;
        UNTIL v_F490 <> '';
        write('':9 - v_F49E, 'Alternate: ');
        v_F490 := '';
        REPEAT
          read(v_00CA, v_F49D);
          IF (len(v_F490) < 12) AND (v_F49D <> chr(13)) THEN
          BEGIN
            IF len(v_F490) >= 1 THEN
            BEGIN
              IF v_F49D IN [chr(1)..chr(26)] THEN
              BEGIN
                v_F49D := chr(ord(v_F49D) + 64);
              END ELSE
              BEGIN
                IF v_F49D IN ['a'..'z'] THEN
                BEGIN
                  v_F49D := chr(ord(v_F49D) - 32);
                END;
              END;
            END;
            write(proc_4368(v_F49D), ' ');
            v_F490 := (v_F490 + v_F49D);
          END;
        UNTIL v_F49D = chr(13);
        v_F809 := v_F809 + 1;
        a_F53C[v_F809].f0 := v_F4A0;
        a_F53C[v_F809].f1 := v_F490;
        writeln;
        v_00EF := TRUE;
      END;
      writeln;
    END;
BEGIN
  v_F80F := ptr(addr(v_F9D4));
  v_F80B := 0;
  v_F809 := 0;
  v_F80D := 1;
  WHILE v_F9D4.f366[v_F80B] <> 0 DO
  BEGIN
    v_F809 := v_F809 + 1;
    move(v_F9D4.f366[v_F80B], a_F53C[v_F809], v_F9D4.f366[v_F80B + 1] + 2);
    v_F80B := (v_F80B + v_F9D4.f366[v_F80B + 1]) + 2;
  END;
  REPEAT
    writeln('ALTERNATE KEY DEFINITIONS:');
    writeln;
    IF v_F809 = 0 THEN
    BEGIN
      writeln('No alternate keys defined');
      writeln;
      v_F806 := proc_24E7('Add(Z), Exit(X), Help(Y)', ['Z', 'X', 'Y']);
    END ELSE
    BEGIN
      IF v_F80D + 9 > v_F809 THEN
      BEGIN
        v_F807 := v_F809 - v_F80D;
      END ELSE
      BEGIN
        v_F807 := 9;
      END;
      FOR v_F80B := 0 TO v_F807 DO
      BEGIN
        v_F7F8 := proc_4459(c_42EA[a_F53C[v_F80D + v_F80B].f0]);
        write(chr(v_F80B + 65), '. Standard: ', v_F7F8, '':9 - len(v_F7F8));
        writeln('Alternate: ', proc_4459(a_F53C[v_F80D + v_F80B].f1));
      END;
      IF v_F809 > 10 THEN
      BEGIN
        writeln;
        writeln('Press RETURN to view more');
      END;
      writeln;
      v_F805 := chr(v_F807 + 65);
      v_F806 := proc_24E7((('Delete(A-' + v_F805) + '), Add(Z), Exit(X), Help(Y)'), ['A'..v_F805, 'Z', 'X', 'Y', chr(13)]);
    END;
    CASE v_F806 OF
      'A'..'J':
      BEGIN
      proc_44F1(((v_F80D + ord(v_F806)) - 65));
      IF (v_F809 > 0) AND (v_F80D > v_F809) THEN
      BEGIN
        v_F80D := v_F80D - 10;
      END;
      END;
      'Z':
      BEGIN
      proc_455C;
      v_F80D := v_F809 - ((v_F809 - 1) MOD 10);
      END;
      'Y':
      proc_499C;
      @13:
      BEGIN
      v_F80D := v_F80D + 10;
      IF v_F80D > v_F809 THEN
      BEGIN
        v_F80D := 1;
      END;
      END;
    END;
  UNTIL v_F806 = 'X';
  v_F80B := 0;
  FOR v_F809 := 1 TO v_F809 DO
  BEGIN
    move(a_F53C[v_F809], v_F9D4.f366[v_F80B], len(a_F53C[v_F809].f1) + 2);
    v_F80B := (v_F80B + len(a_F53C[v_F809].f1)) + 2;
  END;
  fill(v_F9D4.f366[v_F80B], 256 - v_F80B, 0);
END;

BEGIN
END.
