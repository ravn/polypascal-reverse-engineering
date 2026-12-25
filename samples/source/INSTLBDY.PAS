CONST
  maxterm = 40;

TYPE
  str_3 = STRING[3];
  str_4 = STRING[4];
  str_5 = STRING[5];
  str_8 = STRING[8];
  str_12 = STRING[12];
  str_14 = STRING[14];
  str_24 = STRING[24];
  str_31 = STRING[31];
  str_36 = STRING[36];
  str_48 = STRING[48];
  filename = RECORD
    drv: byte;
    nam: ARRAY[1..8] OF char;
    ext: ARRAY[1..3] OF char;
  END;
  extstr = ARRAY[1..3] OF char;
  pdatrec = ARRAY[1..590] OF byte;
  pdatrecptr = ^pdatrec;
  r_14ptr = ^r_14;
  r_630ptr = ^r_630;
  r_14 = RECORD
    pad_1: ARRAY[1..1] OF byte;
    f1: str_12;
  END;
  hdr = RECORD
    f1: byte;
    edofs: integer;
    pstwd: integer;
    f2: ARRAY[1..27] OF byte;
  END;
  hdrptr = ^hdr;
  r_630 = RECORD
    pad_32: ARRAY[1..32] OF byte;
    termname: str_31;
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
    pad_364: ARRAY[1..150] OF byte;
    f364: integer;
    f366: ARRAY[1..256] OF byte;
    f622: byte;
    f623: byte;
    f624: byte;
    f625: byte;
    f626: byte;
    f627: byte;
    hlpstr: filename;
    ermstr: filename;
    wrkstr: filename;
    pasext: extstr;
    bakext: extstr;
    comext: extstr;
    chnext: extstr;
  END;
  arr_450Fptr = ^arr_450F;
  arr_450F = RECORD
    pad_1: ARRAY[1..1] OF byte;
    f1: boolean;
  END;
  arr_E838ptr = ^arr_E838;
  arr_E838 = RECORD
    f0: byte;
    f1: str_12;
  END;
  charset = SET OF char;

VAR
  v_FC48: FILE;
  v_FC18: ARRAY[1..24] OF integer;
  v_FB68: FILE OF pdatrec;
  v_FAB8: FILE OF str_31;
  v_F973: ARRAY[1..250] OF integer;
  v_F971: integer;
  v_F8D5: ARRAY[1..78] OF integer;
  v_F825: text;
  v_EF05: ARRAY[0..1023] OF byte;
  v_ED05: ARRAY[0..511] OF byte;
  v_ED03: integer;
  v_ED01: integer;
  v_ED00: ARRAY[1..1426] OF integer;
  v_ECFE: integer;
  v_ECB5: ARRAY[1..36] OF integer;
  v_EC9C: str_24;
  v_EC89: ARRAY[1..9] OF integer;
  v_EC84: str_4;
  v_EC6B: str_24;
  v_EC58: ARRAY[1..9] OF integer;
  v_EC3F: str_24;
  v_EC3A: str_4;
  v_EC24: ARRAY[1..11] OF integer;
  v_EC22: integer;
  v_EC11: ARRAY[1..8] OF integer;
  v_EC0B: str_5;
  v_EBF1: ARRAY[1..13] OF integer;
  v_EBEF: boolean;
  v_EBE6: str_8;
  v_EBCD: str_24;
  v_EBC3: ARRAY[1..5] OF integer;
  v_EBBE: str_4;
  v_EBBD: char;
  v_E846: ARRAY[1..443] OF integer;
  a_E838: ARRAY[1..1] OF arr_E838;
  v_E799: ARRAY[1..79] OF integer;
  v_E78C: str_12;
  v_E72C: ARRAY[1..48] OF integer;
  v_E71D: str_14;
  v_E6ED: FILE;
  v_E6E3: ARRAY[1..5] OF integer;
  v_E6DF: str_3;
  v_E67C: ARRAY[1..49] OF integer;
  v_E67A: integer;
  v_E672: ARRAY[1..4] OF integer;
  v_E6B2: integer;
  v_E6AE: boolean;
  v_E6AC: char;
  v_E670: integer;
  v_F305: ARRAY[1..40] OF str_31;
  v_00EE: boolean;
  v_00EF: boolean;
  v_E6E0: str_14;
  v_00CA: text;

PROCEDURE proc_26A5;
  VAR
    v_F805: r_630;
  BEGIN
    fill(v_F805.f364, 312, 0);
    v_F805.f364 := 1000;
    v_F805.f622 := 16;
    v_F805.f623 := 255;
    v_F805.f624 := 255;
    v_F805.f625 := 255;
    v_F805.f627 := 2;
    v_F805.hlpstr.drv := 0;
    v_F805.hlpstr.nam := 'PPAS    ';
    v_F805.hlpstr.ext := 'HLP';
    v_F805.ermstr.drv := 0;
    v_F805.ermstr.nam := 'PPAS    ';
    v_F805.ermstr.ext := 'ERM';
    v_F805.wrkstr.drv := 0;
    v_F805.wrkstr.nam := 'WORK    ';
    v_F805.wrkstr.ext := 'PAS';
    v_F805.pasext := 'PAS';
    v_F805.bakext := 'BAK';
    v_F805.comext := 'COM';
    v_F805.chnext := 'CHN';
  END;

PROCEDURE proc_7966;
  VAR
    v_F805: r_630;
    h: hdrptr;
  BEGIN
    h := ptr(addr(v_F805));
    seek(v_FC48, 0);
    blockread(v_FC48, v_EF05, 3, v_E670);
    move(v_EF05, v_F805, 364);
    IF h^.pstwd = $9090 THEN
    BEGIN
      v_ED03 := (h^.edofs + 3) DIV 128 - 2;
      v_ED01 := (h^.edofs + 3) MOD 128;
      seek(v_FC48, v_ED03);
      blockread(v_FC48, v_ED05, 4, v_E670);
      move(v_ED05[v_ED01], v_F805.f364, 312);
    END ELSE
      proc_26A5;
  END;

PROCEDURE proc_7A14;
  VAR
    v_F805: r_630;
    h: hdrptr;
  BEGIN
    h := ptr(addr(v_F805));
    move(v_F805, v_EF05, 364);
    seek(v_FC48, 0);
    blockwrite(v_FC48, v_EF05, 3, v_E670);
    IF h^.pstwd = $9090 THEN
    BEGIN
      move(v_F805.f364, v_ED05[v_ED01], 312);
      seek(v_FC48, v_ED03);
      blockwrite(v_FC48, v_ED05, 4, v_E670);
    END;
  END;

PROCEDURE proc_1F1E(v_ECFB: integer; v_ECF9: integer);
BEGIN
  IF v_ECFB = 1 THEN
  BEGIN
    writeln('^C');
    halt;
  END;
END;

FUNCTION proc_1F4D(v_ECBF: str_24): str_24;
VAR
  v_ECB5: integer;
BEGIN
  v_EC9C := '';
  FOR v_ECB5 := 1 TO len(v_ECBF) DO
  BEGIN
    IF (v_ECBF[v_ECB5] >= 'a') AND (v_ECBF[v_ECB5] <= 'z') THEN
    BEGIN
      v_EC9C := (v_EC9C + chr(ord(v_ECBF[v_ECB5]) - 32));
    END ELSE
    BEGIN
      v_EC9C := (v_EC9C + v_ECBF[v_ECB5]);
    END;
  END;
  proc_1F4D := v_EC9C;
END;

FUNCTION proc_2034(v_EC95: integer; v_EC93: integer): str_4;
CONST
  c_2024: ARRAY[0..15] OF char = '0123456789ABCDEF';
VAR
  v_EC89: integer;
BEGIN
  v_EC84[0] := chr(v_EC93);
  FOR v_EC89 := v_EC93 DOWNTO 1 DO
  BEGIN
    v_EC84[v_EC89] := c_2024[v_EC95 AND 15];
    v_EC95 := v_EC95 SHR 4;
  END;
  proc_2034 := v_EC84;
END;

FUNCTION proc_20B8(v_EC62: str_8): str_24;
VAR
  v_EC58: integer;
BEGIN
  IF v_EC62 = '' THEN
  BEGIN
    v_EC6B := 'Unconfigured';
  END ELSE
  BEGIN
    v_EC3F := '';
    FOR v_EC58 := 1 TO len(v_EC62) DO
    BEGIN
      v_EC3F := ((v_EC3F + proc_2034(ord(v_EC62[v_EC58]), 2)) + ' ');
    END;
    v_EC6B := copy(v_EC3F, 1, (len(v_EC3F) - 1));
  END;
END;

PROCEDURE proc_21C4(v_EC2E: integer);
VAR
  v_EC24: integer;
BEGIN
  FOR v_EC24 := 1 TO v_EC2E DO
  BEGIN
    write(' ');
  END;
END;

FUNCTION proc_22B5(v_EC00: integer): str_8;
VAR
  v_EBF6: integer;
  v_EBF4: integer;
  v_EBF2: integer;
  v_EBF0: integer;
BEGIN
  REPEAT
    buflen := (v_EC00 * 3) - 1;
    read(v_EBCD);
    v_EBCD := (v_EBCD + chr(13));
    v_EBEF := FALSE;
    v_EBF0 := 1;
    v_EBF2 := 0;
    REPEAT
      WHILE v_EBCD[v_EBF0] = ' ' DO
      BEGIN
        v_EBF0 := succ(v_EBF0);
      END;
      IF v_EBCD[v_EBF0] = chr(13) THEN
      BEGIN
        v_EBF4 := 0;
      END ELSE
      BEGIN
        WHILE (NOT (v_EBCD[v_EBF0] IN [' ', chr(13)])) DO
        BEGIN
          v_EBF0 := succ(v_EBF0);
        END;
        val(('$' + copy(v_EBCD, v_EBF4, v_EBF0 - v_EBF4)), v_EBF6, v_EBF4);
        v_EBF2 := succ(v_EBF2);
        v_EBE6[v_EBF2] := chr(v_EBF6);
      END;
    UNTIL (v_EBCD[v_EBF0] = chr(13)) OR (v_EBF4 <> 0);
    IF v_EBF4 <> 0 THEN
    BEGIN
      proc_21C4((len(v_EBCD) - 1));
    END;
  UNTIL v_EBF4 = 0;
  v_EBE6[0] := chr(v_EBF2);
  writeln;
  proc_22B5 := v_EBE6;
END;

FUNCTION proc_2516(v_EB8C: str_48; v_EB6C: charset): char;
VAR
  v_EB63: char;
BEGIN
  write(v_EB8C, ': ');
  REPEAT
    read(v_00CA, v_EB63);
    IF (v_EB63 >= 'a') AND (v_EB63 <= 'z') THEN
    BEGIN
      v_EB63 := chr(ord(v_EB63) - 32);
    END;
  UNTIL v_EB63 IN v_EB6C;
  IF v_EB63 = chr(13) THEN
  BEGIN
    proc_21C4((len(v_EB8C) + 2));
  END ELSE
  BEGIN
    writeln(v_EB63);
    writeln;
  END;
  v_EBBD := v_EB63;
END;

PROCEDURE proc_25F0;
VAR
  v_EB5A: char;
BEGIN
  write('Press RETURN...');
  REPEAT
    read(v_00CA, v_EB5A);
  UNTIL v_EB5A = chr(13);
  proc_21C4(15);
END;

  FUNCTION proc_2460: integer;
  VAR
    v_EBCB: integer;
    BEGIN
      REPEAT
        read(v_EBBE);
        v_EBBE := proc_1F4D(v_EBBE);
        IF (v_EBBE <> 'YES') AND (v_EBBE <> 'NO') THEN
        BEGIN
          proc_21C4(len(v_EBBE));
        END;
      UNTIL (v_EBBE = 'YES') OR (v_EBBE = 'NO');
      IF v_EBBE = 'YES' THEN
      BEGIN
        v_EBCB := 255;
      END ELSE
      BEGIN
        v_EBCB := 0;
      END;
      writeln;
    END;

PROCEDURE proc_7051;
VAR
  v_F805: r_630;
  v_EB3A: r_630ptr;
  v_EB39: char;
  PROCEDURE proc_6B5B;
    PROCEDURE proc_263F;
    VAR
      v_F805: r_630;
    BEGIN
      fill(v_F805.termname, 332, 0);
      v_F805.f64 := 79;
      v_F805.f65 := 24;
      v_F805.f66 := @27'=';
      v_F805.f86 := 32;
      v_F805.f88 := @26;
    END;
  BEGIN
    write('Clear configuration data (YES/NO)? ');
    IF proc_2460 <> 0 THEN
    BEGIN
      proc_263F;
      proc_26A5;
    END;
    writeln;
  END;

  PROCEDURE proc_6BA8;
    BEGIN
      writeln('To do a complete installation of PolyPascal you should go through');
      writeln('all functions of this menu (the order in which you do it is of no');
      writeln('importance,  as  long as you make sure that all fields within all');
      writeln('menus have be inspected and modified if necessary).');
      writeln;
      writeln('CRT CONFIGURATION.  This function is used to view  and/or  modify');
      writeln('the CRT configuration table.');
      writeln;
      writeln('KEYBOARD CONFIGURATION.  This  function  is used to  view  and/or');
      writeln('modify alternate key definitions.');
      writeln;
      writeln('EDITOR CONFIGURATION. This function is used to view and/or modify');
      writeln('the editor configuration table.');
      writeln;
      writeln('MISCELLANEOUS DATA.  This  function  allows you  to  view  and/or');
      writeln('modify various system parameters.');
      writeln;
      proc_25F0;
      writeln('CLEAR CONFIGURATION DATA.  This function will initialize all con-');
      writeln('figuration data fields to some appropriate default values. If you');
      writeln('are about to install a new terminal, use this function before the');
      writeln('above ones - this will save you the trouble of manually  removing');
      writeln('the existing values.');
      writeln;
      proc_25F0;
    END;
  FUNCTION proc_21F7(v_EC20: integer; v_EC1E: integer): integer;
  VAR
    v_EC14: integer;
    v_EC12: integer;
    v_EC11: boolean;
    BEGIN
      REPEAT
        read(v_EC0B);
        IF v_EC0B = '' THEN
        BEGIN
          v_EC11 := FALSE;
        END ELSE
        BEGIN
          val(v_EC0B, v_EC14, v_EC12);
          v_EC11 := ((v_EC12 = 0) AND (v_EC14 >= v_EC20)) AND (v_EC14 <= v_EC1E);
        END;
        IF NOT (v_EC11) THEN
        BEGIN
          proc_21C4(len(v_EC0B));
        END;
      UNTIL v_EC11;
      writeln;
    END;

  FUNCTION proc_2181(v_EC38: integer): str_4;
    BEGIN
      IF v_EC38 <> 0 THEN
      BEGIN
        v_EC3A := 'YES';
      END ELSE
      BEGIN
        v_EC3A := 'NO';
      END;
    END;

  PROCEDURE proc_6724;
    CONST
      pa: str_36 = 'A. Use backup files (YES/NO)......: ';
      pb: str_36 = 'B. Error message mode (0/1/2).....: ';
      pc: str_36 = 'C. Help file name.................: ';
      pd: str_36 = 'D. Error message file name........: ';
      pe: str_36 = 'E. Default workfile name..........: ';
      pf: str_36 = 'F. Default text file type.........: ';
      pg: str_36 = 'G. Default backup file type.......: ';
      ph: str_36 = 'H. Default program file type......: ';
      pi: str_36 = 'I. Default object file type.......: ';
      pj: str_36 = 'J. Configuration name.............: ';
    VAR
      ch: char;
      v_F805: r_630;

    PROCEDURE proc_5FE3;
      BEGIN
        writeln('USE BAK FILES.  This field must be either YES or NO. If it is set');
        writeln('to YES,  duplicate files will have their type changed to BAK when');
        writeln('the SAVE command is used to save a file.  Otherwise,  such  files');
        writeln('are simply deleted.');
        writeln;
        writeln('ERROR MESSAGE MODE.  The error message mode can be either 0, 1 or');
        writeln('2.  0 means that the error message file should never be loaded. 1');
        writeln('means  that the error message file should only be loaded  if  the');
        writeln('user  confirms it (by answering yes to the prompt when PolyPascal');
        writeln('is  started),  and  2 means that the error  message  file  should');
        writeln('always  be  loaded.  If the error message file is not loaded  the');
        writeln('compiler will output only error numbers and not messages.');
        writeln;
        writeln('HELP FILE NAME. The name of the PolyPascal help file.');
        writeln;
        writeln('ERROR MESSAGE FILE NAME. The name of the PolyPascal error message');
        writeln('file.');
        writeln;
        writeln('DEFAULT WORKFILE NAME. The workfile name is set to this file name');
        writeln('when PolyPascal is started and when the ZAP command is used.');
        writeln;
        proc_25F0;
        writeln('DEFAULT TEXT FILE TYPE.  The default type used by the LOAD,  SAVE');
        writeln('and NAME commands.');
        writeln;
        writeln('DEFAULT BACKUP FILE TYPE.  The  type used by the SAVE command  to');
        writeln('create backup files.');
        writeln;
        writeln('DAFAULT PROGRAM FILE TYPE.  The default type used by the  PROGRAM');
        writeln('command.');
        writeln;
        writeln('DEFAULT OBJECT FILE TYPE.  The  default type used by  the  OBJECT');
        writeln('command.');
        writeln;
        writeln('CONFIGURATION NAME.  This function is used to define the name  of');
        writeln('the current  configuration.  If no name is installed,  PolyPascal');
        writeln('will not run, since this indicates an unconfigured copy.');
        writeln;
        proc_25F0;
      END;
    PROCEDURE proc_5F96(VAR ext: extstr);
      VAR
        s: str_3;
      BEGIN
        buflen := 3;
        readln(s);
        s := proc_1F4D(s) + '   ';
        move(s[1], ext, 3);
      END;
    PROCEDURE proc_5F05(VAR fn: filename);
      VAR
        s: str_14;
        f: FILE;
      BEGIN
        REPEAT
          buflen := 14;
          read(s);
          assign(f, s);
          move(mem[addr(f) + 12], fn, 12);
          IF fn.nam[1] = ' ' THEN
            proc_21C4(len(s));
        UNTIL fn.nam[1] <> ' ';
        writeln;
      END;
    FUNCTION proc_5DA5(fn: filename): str_14;
      VAR
        i: integer;
        s: str_14;
      BEGIN
        fn.drv := fn.drv AND $7F;
        IF fn.drv = 0 THEN
          s := ''
        ELSE
          s := chr(fn.drv + 64) + ':';
        FOR i := 1 TO 8 DO
          IF fn.nam[i] <> ' ' THEN
            s := s + fn.nam[i];
        s := s + '.';
        FOR i := 1 TO 3 DO
          IF fn.ext[i] <> ' ' THEN
            s := s + fn.ext[i];
        proc_5DA5 := s;
      END;
    BEGIN
      REPEAT
        writeln('MISCELLANEOUS DATA:');
        writeln;
        writeln(pa, proc_2181(v_F805.f623));
        writeln(pb, v_F805.f627);
        writeln(pc, proc_5DA5(v_F805.hlpstr));
        writeln(pd, proc_5DA5(v_F805.ermstr));
        writeln(pe, proc_5DA5(v_F805.wrkstr));
        writeln(pf, v_F805.pasext);
        writeln(pg, v_F805.bakext);
        writeln(ph, v_F805.comext);
        writeln(pi, v_F805.chnext);
        writeln(pj, v_F805.termname);
        writeln;
        ch := proc_2516('Edit(A-J), Exit(X), Help(Y)', ['A'..'J', 'X', 'Y']);
        CASE ch OF
          'A': BEGIN
                 write(pa);
                 v_F805.f623 := proc_2460;
               END;
          'B': BEGIN
                 write(pb);
                 v_F805.f627 := proc_21F7(0, 2);
               END;
          'C': BEGIN
                 write(pc);
                 proc_5F05(v_F805.hlpstr);
                 v_F805.hlpstr.drv := v_F805.hlpstr.drv + $80;
               END;
          'D': BEGIN
                 write(pd);
                 proc_5F05(v_F805.ermstr);
                 v_F805.ermstr.drv := v_F805.ermstr.drv + $80;
               END;
          'E': BEGIN
                 write(pe);
                 proc_5F05(v_F805.wrkstr);
               END;
          'F': BEGIN
                 write(pf);
                 proc_5F96(v_F805.pasext);
               END;
          'G': BEGIN
                 write(pg);
                 proc_5F96(v_F805.bakext);
               END;
          'H': BEGIN
                 write(ph);
                 proc_5F96(v_F805.comext);
               END;
          'I': BEGIN
                 write(pi);
                 proc_5F96(v_F805.chnext);
               END;
          'J': BEGIN
                 write(pj);
                 buflen := 31;
                 readln(v_F805.termname);
               END;
          'Y': proc_5FE3;
        END;
        IF ch IN ['A'..'J'] THEN
          writeln;
      UNTIL ch = 'X';
    END;
  PROCEDURE proc_59A6;
    CONST
      pa: str_36 = 'A. Insert mode on (YES/NO)........: ';
      pb: str_36 = 'B. Auto-indent on (YES/NO)........: ';
      pc: str_36 = 'C. Taulate mode on (YES/NO).......: ';
      pd: str_36 = 'D. Replace prompt delay...........: ';
      pe: str_36 = 'E. Side scroll step value.........: ';
    VAR
      ch: char;
      v_F805: r_630;

    PROCEDURE proc_55B1;
      BEGIN
        writeln('INSERT MODE ON.  This  field defined the  initial  state  of  the');
        writeln('insert mode (INS) when PolyPascal is started.');
        writeln;
        writeln('AUTO-INDENT ON. This field defines the initial state of the auto-');
        writeln('indent tabulator (AUT) when PolyPascal is started.');
        writeln;
        writeln('TABS MODE ON. This field defines the initial state of the tabula-');
        writeln('tor mode (TAB) when PolyPascal is started.');
        writeln;
        writeln('REPLACE PROMPT DELAY. This field is used only by the find/replace');
        writeln('function in the editor. It defines the delay used when moving the');
        writeln('cursor  alternately  between  the replace prompt  and  the  text.');
        writeln('Experiment  to find a suitable value (typical values  range  from');
        writeln('200 to 2000).');
        writeln;
        writeln('SIDE SCROLL STEP VALUE.  This field defines the step size used by');
        writeln('the editor when it scrolls sidewards.  The minimum value is 1 and');
        writeln('the maximum value is the screen width less one.');
        writeln;
        proc_25F0;
      END;
  BEGIN
    REPEAT
      writeln('EDITOR CONFIGURATION TABLE:');
      writeln;
      writeln(pa, proc_2181(v_F805.f624));
      writeln(pb, proc_2181(v_F805.f625));
      writeln(pc, proc_2181(v_F805.f626));
      writeln(pd, v_F805.f364);
      writeln(pe, v_F805.f622);
      writeln;
      ch := proc_2516('Edit(A-E), Exit(X), Help(Y)', ['A'..'E', 'X', 'Y']);
      CASE ch OF
        'A': BEGIN
               write(pa);
               v_F805.f624 := proc_2460;
             END;
        'B': BEGIN
               write(pb);
               v_F805.f625 := proc_2460;
             END;
        'C': BEGIN
               write(pc);
               v_F805.f626 := proc_2460;
             END;
        'D': BEGIN
               write(pd);
               v_F805.f364 := proc_21F7(0, 32767);
             END;
        'E': BEGIN
               write(pe);
               v_F805.f622 := proc_21F7(1, pred(v_F805.f64));
             END;
        'Y': proc_55B1;
      END;
      IF ch IN ['A'..'E'] THEN
        writeln;
    UNTIL ch = 'X';
  END;

  FUNCTION proc_458D(v_E833: char): str_3;
  VAR
    v_E834: str_3;
    BEGIN
      CASE v_E833 OF
        ' '..'~',@128..@255:
        v_E834 := '"' + v_E833 + '"';
        @8:
        v_E834 := 'BS';
        @13:
        v_E834 := 'CR';
        @27:
        v_E834 := 'ESC';
        @127:
        v_E834 := 'DEL';
        OTHERWISE
        v_E834 := '^' + chr(ord(v_E833) + 64);
      END;
    END;

  FUNCTION proc_467E(v_E7ED: str_12): str_48;
  VAR
    v_E7FA: str_48;
    v_E7E3: integer;
    v_E7B2: str_48;
    BEGIN
      v_E7B2 := '';
      FOR v_E7E3 := 1 TO len(v_E7ED) DO
      BEGIN
        v_E7B2 := ((v_E7B2 + proc_458D(v_E7ED[v_E7E3])) + ' ');
      END;
      v_E7FA := copy(v_E7B2, 1, (len(v_E7B2) - 1));
    END;

  PROCEDURE proc_5055;
  TYPE
    t_450F = ARRAY[1..42] OF STRING[2];
  CONST
    c_450F: t_450F = ('^J','^S','^D','^A','^F','^Q^S','^Q^D','^E','^X',
      '^Q^E','^Q^X','^R','^C','^Q^R','^Q^C','^H','^G','^Q^H','^Q^Y','^T',
      '^Y','^M','^I','^N','^V','^Z','^B','^W','^Q^F','^Q^A','^L','^K^B',
      '^K^K','^K^Y','^K^C','^K^V','^K^P','^K^R','^K^W','^K^H','^K^D','^K^X');
  VAR
    v_F805: r_630;
    v_EB0B: r_630ptr;
    v_EB09: integer;
    v_EB07: integer;
    v_EB05: integer;
    v_EB03: integer;
    v_EB02: char;
    v_EB01: char;
    v_EAF4: str_12;

    PROCEDURE proc_4BC1;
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
        proc_25F0;
      END;

    PROCEDURE proc_4781;
    VAR
      v_EB05: integer;
      v_EB03: integer;
      v_EB02: char;
      v_EB01: char;
      v_EAF4: str_12;
      v_E834: str_3;
      v_E833: char;
      v_E7FA: str_48;
      v_E7ED: integer;
      v_E7E3: integer;
      v_E7B2: str_48;
      v_E7B0: integer;
      v_E7A6: integer;
      v_E79C: integer;
      v_E79A: integer;
      v_E799: char;
      BEGIN
        v_E79A := 0;
        FOR v_E79C := 1 TO v_EB05 DO
        BEGIN
          v_E79A := (v_E79A + len(a_E838[v_EB05].f1)) + 2;
        END;
        IF (v_EB05 = 50) OR (v_E79A > 240) THEN
        BEGIN
          writeln('No room for further definitions');
        END ELSE
        BEGIN
          v_00EF := FALSE;
          write('Standard: ');
          REPEAT
            read(v_00CA, v_E799);
            v_E79C := 1;
            WHILE (v_E79C < 42) AND (v_E799 <> c_450F[v_E79C][1]) DO
            BEGIN
              v_E79C := v_E79C + 1;
            END;
            IF c_450F[v_E79C][1] = v_E799 THEN
            BEGIN
              v_E78C := v_E799;
              write(proc_467E(v_E799), ' ');
              v_E79A := len(proc_467E(v_E799)) + 1;
              IF len(c_450F[v_E79C]) = 2 THEN
              BEGIN
                read(v_00CA, v_E799);
                v_E78C := (v_E78C + v_E799);
                v_E79C := 1;
                WHILE (v_E79C < 42) AND (v_E78C <> c_450F[v_E79C]) DO
                BEGIN
                  v_E79C := v_E79C + 1;
                END;
                IF v_E78C = c_450F[v_E79C] THEN
                BEGIN
                  v_E78C := (v_E78C + v_E799);
                  write(proc_467E(v_E799), ' ');
                  v_E79A := (v_E79A + len(proc_467E(v_E799))) + 1;
                END ELSE
                BEGIN
                  v_E78C := '';
                  proc_21C4(v_E79A);
                END;
              END;
            END ELSE
            BEGIN
              v_E78C := '';
            END;
          UNTIL v_E78C <> '';
          write('':9 - v_E79A, 'Alternate: ');
          v_E78C := '';
          REPEAT
            read(v_00CA, v_E799);
            IF (len(v_E78C) < 12) AND (v_E799 <> chr(13)) THEN
            BEGIN
              IF len(v_E78C) >= 1 THEN
              BEGIN
                IF v_E799 IN [chr(1)..chr(26)] THEN
                BEGIN
                  v_E799 := chr(ord(v_E799) + 64);
                END ELSE
                BEGIN
                  IF v_E799 IN ['a'..'z'] THEN
                  BEGIN
                    v_E799 := chr(ord(v_E799) - 32);
                  END;
                END;
              END;
              write(proc_458D(v_E799), ' ');
              v_E78C := (v_E78C + v_E799);
            END;
          UNTIL v_E799 = chr(13);
          v_EB05 := v_EB05 + 1;
          a_E838[v_EB05].f0 := v_E79C;
          a_E838[v_EB05].f1 := v_E78C;
          writeln;
          v_00EF := TRUE;
        END;
        writeln;
      END;

    PROCEDURE proc_4716(v_E7B0: integer);
    VAR
      v_EB05: integer;
      v_E7A6: integer;
      BEGIN
        FOR v_E7A6 := (v_E7B0 + 1) TO v_EB05 DO
        BEGIN
          a_E838[v_E7A6 - 1] := a_E838[v_E7A6];
        END;
        v_EB05 := v_EB05 - 1;
      END;
    BEGIN
      v_EB0B := ptr(addr(v_F805));
      v_EB07 := 0;
      v_EB05 := 0;
      v_EB09 := 1;
      WHILE v_F805.f366[v_EB07] <> 0 DO
      BEGIN
        v_EB05 := v_EB05 + 1;
        move(v_F805.f366[v_EB07], a_E838[v_EB05], v_F805.f366[v_EB07 + 1] + 2);
        v_EB07 := (v_EB07 + v_F805.f366[v_EB07 + 1]) + 2;
      END;
      REPEAT
        writeln('ALTERNATE KEY DEFINITIONS:');
        writeln;
        IF v_EB05 = 0 THEN
        BEGIN
          writeln('No alternate keys defined');
          writeln;
          v_EB02 := proc_2516('Add(Z), Exit(X), Help(Y)', ['Z', 'X', 'Y']);
        END ELSE
        BEGIN
          IF v_EB09 + 9 > v_EB05 THEN
          BEGIN
            v_EB03 := v_EB05 - v_EB09;
          END ELSE
          BEGIN
            v_EB03 := 9;
          END;
          FOR v_EB07 := 0 TO v_EB03 DO
          BEGIN
            v_EAF4 := proc_467E(c_450F[a_E838[v_EB09 + v_EB07].f0]);
            write(chr(v_EB07 + 65), '. Standard: ', v_EAF4, '':9 - len(v_EAF4));
            writeln('Alternate: ', proc_467E(a_E838[v_EB09 + v_EB07].f1));
          END;
          IF v_EB05 > 10 THEN
          BEGIN
            writeln;
            writeln('Press RETURN to view more');
          END;
          writeln;
          v_EB01 := chr(v_EB03 + 65);
          v_EB02 := proc_2516((('Delete(A-' + v_EB01) + '), Add(Z), Exit(X), Help(Y)'), ['A'..v_EB01, 'Z', 'X', 'Y', chr(13)]);
        END;
        CASE v_EB02 OF
          'A'..'J':
          BEGIN
          proc_4716(((v_EB09 + ord(v_EB02)) - 65));
          IF (v_EB05 > 0) AND (v_EB09 > v_EB05) THEN
          BEGIN
            v_EB09 := v_EB09 - 10;
          END;
          END;
          'Z':
          BEGIN
          proc_4781;
          v_EB09 := v_EB05 - ((v_EB05 - 1) MOD 10);
          END;
          'Y':
          proc_4BC1;
          @13:
          BEGIN
          v_EB09 := v_EB09 + 10;
          IF v_EB09 > v_EB05 THEN
          BEGIN
            v_EB09 := 1;
          END;
          END;
        END;
      UNTIL v_EB02 = 'X';
      v_EB07 := 0;
      FOR v_EB05 := 1 TO v_EB05 DO
      BEGIN
        move(a_E838[v_EB05], v_F805.f366[v_EB07], len(a_E838[v_EB05].f1) + 2);
        v_EB07 := (v_EB07 + len(a_E838[v_EB05].f1)) + 2;
      END;
      fill(v_F805.f366[v_EB07], 256 - v_EB07, 0);
    END;


  PROCEDURE proc_3AD9;
  VAR
    v_F805: r_630;
    v_EB31: r_630ptr;
    v_EB2F: integer;
    v_EB2E: char;
    v_EB2D: char;
    v_EB2C: char;
    v_EB2B: char;

    PROCEDURE proc_2B59;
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
        proc_25F0;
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
        proc_25F0;
      END;

    PROCEDURE proc_33AB;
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
        proc_25F0;
      END;

    PROCEDURE proc_37F9;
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
        proc_25F0;
      END;
    BEGIN
      v_EB2F := 1;
      v_EB31 := ptr(addr(v_F805));
      REPEAT
        writeln('CRT CONFIGURATION TABLE (SECTION ', v_EB2F, '):');
        writeln;
        CASE v_EB2F OF
          1:
          BEGIN
          writeln('A. Screen width (in characters)...: ', v_EB31^.f64);
          writeln('B. Screen height (in lines).......: ', v_EB31^.f65);
          writeln('C. GOTOXY lead-in sequence........: ', proc_20B8(v_EB31^.f66));
          writeln('D. GOTOXY separator sequence......: ', proc_20B8(v_EB31^.f75));
          writeln('E. GOTOXY terminator sequence.....: ', proc_20B8(v_EB31^.f80));
          writeln('F. Line before column (YES/NO)....: ', proc_2181(255 - v_EB31^.f85));
          writeln('G. Coordinate offset..............: ', v_EB31^.f86);
          writeln('H. Coordinate format (0/2/3)......: ', v_EB31^.f87);
          v_EB2D := 'H';
          END;
          2:
          BEGIN
          writeln('A. CLRHOM sequence................: ', proc_20B8(v_EB31^.f88));
          writeln('B. CLREOS sequence................: ', proc_20B8(v_EB31^.f97));
          writeln('C. CLREOL sequence................: ', proc_20B8(v_EB31^.f106));
          writeln('D. INSLIN sequence................: ', proc_20B8(v_EB31^.f115));
          writeln('E. DELLIN sequence................: ', proc_20B8(v_EB31^.f124));
          v_EB2D := 'E';
          END;
          3:
          BEGIN
          writeln('A. RVSON sequence.................: ', proc_20B8(v_EB31^.f133));
          writeln('B. RVSOFF sequence................: ', proc_20B8(v_EB31^.f142));
          writeln('C. INTON sequence.................: ', proc_20B8(v_EB31^.f151));
          writeln('D. INTOFF sequence................: ', proc_20B8(v_EB31^.f160));
          writeln('E. ULNON sequence.................: ', proc_20B8(v_EB31^.f169));
          writeln('F. ULNOFF sequence................: ', proc_20B8(v_EB31^.f178));
          writeln('G. BLKON sequence.................: ', proc_20B8(v_EB31^.f187));
          writeln('H. BLKOFF sequence................: ', proc_20B8(v_EB31^.f196));
          writeln('I. ALLOFF sequence................: ', proc_20B8(v_EB31^.f205));
          v_EB2D := 'I';
          END;
        END;
        writeln;
        writeln('Press RETURN to view more');
        writeln;
        v_EB2E := proc_2516((('Edit(A-' + v_EB2D) + '), All(Z), Exit(X), Help(Y)'), ['A'..v_EB2D, 'Z', 'X', 'Y', chr(13)]);
        IF v_EB2E = chr(13) THEN
        BEGIN
          IF v_EB2F = 3 THEN
          BEGIN
            v_EB2F := 1;
          END ELSE
          BEGIN
            v_EB2F := v_EB2F + 1;
          END;
        END ELSE
        BEGIN
          IF v_EB2E = 'Z' THEN
          BEGIN
            v_EB2C := 'A';
            v_EB2B := v_EB2D;
          END ELSE
          BEGIN
            v_EB2C := v_EB2E;
            v_EB2B := v_EB2E;
          END;
          FOR v_EB2E := v_EB2C TO v_EB2B DO
          BEGIN
            CASE v_EB2F OF
              1:
              BEGIN
              CASE v_EB2E OF
                'A':
                BEGIN
                write('A. Screen width (in characters)...: ');
                v_F805.f64 := proc_21F7(40, 255);
                END;
                'B':
                BEGIN
                write('B. Screen height (in lines).......: ');
                v_F805.f65 := proc_21F7(8, 255);
                END;
                'C':
                BEGIN
                write('C. GOTOXY lead-in sequence........: ');
                v_F805.f66 := proc_22B5(8);
                END;
                'D':
                BEGIN
                write('D. GOTOXY separator sequence......: ');
                v_F805.f75 := proc_22B5(4);
                END;
                'E':
                BEGIN
                write('E. GOTOXY terminator sequence.....: ');
                v_F805.f80 := proc_22B5(4);
                END;
                'F':
                BEGIN
                write('F. Line before column (YES/NO)....: ');
                v_F805.f85 := (255 - proc_2460);
                END;
                'G':
                BEGIN
                write('G. Coordinate offset..............: ');
                v_F805.f86 := proc_21F7(0, 255);
                END;
                'H':
                BEGIN
                write('H. Coordinate format (0/2/3)......: ');
                v_F805.f87 := proc_21F7(0, 3);
                END;
                'Y':
                proc_2B59;
              END;
              END;
              2:
              BEGIN
              CASE v_EB2E OF
                'A':
                BEGIN
                write('A. CLRHOM sequence................: ');
                v_F805.f88 := proc_22B5(8);
                END;
                'B':
                BEGIN
                write('B. CLREOS sequence................: ');
                v_F805.f97 := proc_22B5(8);
                END;
                'C':
                BEGIN
                write('C. CLREOL sequence................: ');
                v_F805.f106 := proc_22B5(8);
                END;
                'D':
                BEGIN
                write('D. INSLIN sequence................: ');
                v_F805.f115 := proc_22B5(8);
                END;
                'E':
                BEGIN
                write('E. DELLIN sequence................: ');
                v_F805.f124 := proc_22B5(8);
                END;
                'Y':
                proc_33AB;
              END;
              END;
              3:
              BEGIN
              CASE v_EB2E OF
                'A':
                BEGIN
                write('A. RVSON sequence.................: ');
                v_F805.f133 := proc_22B5(8);
                END;
                'B':
                BEGIN
                write('B. RVSOFF sequence................: ');
                v_F805.f142 := proc_22B5(8);
                END;
                'C':
                BEGIN
                write('C. INTON sequence.................: ');
                v_F805.f151 := proc_22B5(8);
                END;
                'D':
                BEGIN
                write('D. INTOFF sequence................: ');
                v_F805.f160 := proc_22B5(8);
                END;
                'E':
                BEGIN
                write('E. ULNON sequence.................: ');
                v_F805.f169 := proc_22B5(8);
                END;
                'F':
                BEGIN
                write('F. ULNOFF sequence................: ');
                v_F805.f178 := proc_22B5(8);
                END;
                'G':
                BEGIN
                write('G. BLKON sequence.................: ');
                v_F805.f187 := proc_22B5(8);
                END;
                'H':
                BEGIN
                write('H. BLKOFF sequence................: ');
                v_F805.f196 := proc_22B5(8);
                END;
                'I':
                BEGIN
                write('I. ALLOFF sequence................: ');
                v_F805.f205 := proc_22B5(8);
                END;
                'Y':
                proc_37F9;
              END;
              END;
            END;
          END;
          IF v_EB2E IN ['A'..v_EB2D] THEN
          BEGIN
            writeln;
          END;
        END;
      UNTIL v_EB2E = 'X';
    END;
BEGIN
  v_EB3A := ptr(addr(v_F805));
  REPEAT
    writeln('MAIN CONFIGURATION MENU:');
    writeln;
    writeln('1. CRT configuration');
    writeln('2. Keyboard configuration');
    writeln('3. Editor configuration');
    writeln('4. Miscellaneous data');
    writeln('5. Clear configuration data');
    writeln;
    v_EB39 := proc_2516('Function(1-5), Exit(X), Help(Y)', ['1'..'5', 'X', 'Y']);
    CASE v_EB39 OF
      '1':
      proc_3AD9;
      '2':
      proc_5055;
      '3':
      proc_59A6;
      '4':
      proc_6724;
      '5':
      proc_6B5B;
      'Y':
      proc_6BA8;
    END;
  UNTIL v_EB39 = 'X';
END;

  PROCEDURE proc_71FA;
  BEGIN
    writeln('The INSTALL.TRM and INSTALL.DAT data files are not present on the');
    writeln('default  drive,  and therefore you cannot load or  save  standard');
    writeln('configurations.');
    writeln;
    proc_25F0;
  END;

PROCEDURE proc_resetdisks;
  BEGIN
    bdos(37, -1);
  END;
PROCEDURE proc_773B(load: boolean);
  VAR
    i: integer;
    c: integer;
    cc: integer;
    ch: char;
    done: boolean;
    ls: str_4;
    v_F805: r_630;

  PROCEDURE proc_73EC;
    BEGIN
      writeln('To  load a standard configuration,  simply press the letter deno-');
      writeln('ting that configuration.  If none of the standard  configurations');
      writeln('mentioned  match your computer system,  you will have to  install');
      writeln('PolyPascal manually (using function 2 on the main menu).');
      writeln;
      proc_25F0;
    END;

  PROCEDURE proc_7528;
    BEGIN
      writeln('To  save  the current configuration as a standard  configuration,');
      writeln('use  the RETURN key to move to a section that contains  an  empty');
      writeln('entry,  and enter the letter of that entry.  You may, if you wish');
      writeln('save  the  current  configuration on top of  an  existing  confi-');
      writeln('guration,  in which case that cofiguration is lost.  Note that if');
      writeln('the name of the configuration you save is empty,  you will not be');
      writeln('able to load the configuration again.');
      writeln;
      proc_25F0;
    END;

  PROCEDURE proc_7378;
    VAR
      p: pdatrecptr;
    BEGIN
      seek(v_FAB8, c - 1);
      write(v_FAB8, v_F805.termname);
      p := ptr(addr(v_F805.termname));
      seek(v_FB68, c - 1);
      write(v_FB68, p^);
      v_F305[c] := v_F805.termname;
      done := true;
    END;
  PROCEDURE proc_72C2;
    VAR
      ch: char;
      p: pdatrecptr;
    BEGIN
      IF v_F305[c] <> '' THEN
      BEGIN
        p := ptr(addr(v_F805.termname));
        seek(v_FB68, c - 1);
        read(v_FB68, p^);
        done := true;
      END ELSE
      BEGIN
        write('ERROR: Undefined configuration. Press RETURN...');
        REPEAT
          read(v_00CA, ch);
        UNTIL ch = chr(13);
        proc_21C4(47);
      END;
    END;
BEGIN
  IF v_00EE THEN
  BEGIN
    cc := 1;
    done := false;
    IF load THEN
      ls := 'Load'
    ELSE
      ls := 'Save';
    REPEAT
      writeln('STANDARD CONFIGURATIONS (MENU ', (cc + 9) DIV 10, '):');
      writeln;
      FOR i := 0 TO 9 DO
        writeln(chr(i + 65), '. ', v_F305[cc + i]);
      writeln;
      writeln('Press RETURN to view more');
      writeln;
      ch := proc_2516(ls + '(A-J), Exit(X), Help(Y)', ['A'..'J', 'X', 'Y', chr(13)]);
      CASE ch OF
        'A'..'J': BEGIN
                    c := cc + ord(ch) - 65;
                    IF load THEN
                      proc_72C2
                    ELSE
                      proc_7378;
                  END;
        'X': done := true;
        'Y': IF load THEN
               proc_73EC
             ELSE
               proc_7528;
        @13: BEGIN
                   cc := cc + 10;
                   IF cc > maxterm THEN
                     cc := 1;
                 END;
      END;
    UNTIL done;
  END ELSE
    proc_71FA;
END;

FUNCTION proc_5EFA: integer;
BEGIN
END;

PROCEDURE proc_7A8B;
BEGIN
  writeln('LOAD STANDARD CONFIGURATION.  This  function is used  to  load  a');
  writeln('standard  configuration,  i.e.  to  load all the parameters  that');
  writeln('define  a specific computer system.  If your computer  system  is');
  writeln('among  the  standard configurations,  then all you need to do  to');
  writeln('install PolyPascal is to load that configuration and exit.  If it');
  writeln('is not,  you must define your computer system manually, using the');
  writeln('function described below.');
  writeln;
  writeln('EDIT CONFIGURATION PARAMETERS.  This function is used to  set  up');
  writeln('new  configurations  and to edit an  existing  configuration.  It');
  writeln('allows  you  to view and/or modify all parameters that  define  a');
  writeln('specific  computer system.  If your computer is not mentioned  in');
  writeln('the  list of standard configurations (see above),  you  must  use');
  writeln('this function to define it manually.');
  writeln;
  writeln('SAVE A STANDARD CONFIGURATION.  This function is used to  add  an');
  writeln('entry to the list of standard configurations.  Normally, you will');
  writeln('not need to use this function.');
  writeln;
  proc_25F0;
END;

