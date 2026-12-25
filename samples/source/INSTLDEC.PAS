PROGRAM install; {$A+,R-}

{$I INSTLBDY}

VAR
  v_F805: r_630;

BEGIN
  ehaddr := addr(proc_1F1E);
  writeln;
  writeln('              PolyPascal-80 V3.10 Install Program');
  writeln;
  writeln('                      Copyright (C) 1985');
  writeln('                   PolyData MicroCenter A/S');
  writeln;
  writeln;
  writeln('This  program is used to view and modify the adjustable parts  of');
  writeln('PolyPascal.  If your copy of PolyPascal is unconfigured, then be-');
  writeln('fore you can use it,  you must install it using this program.  If');
  writeln('your copy is already set up for a specific computer system, there');
  writeln('is no need to run this program,  unless you wish to make personal');
  writeln('adjustments.');
  writeln;
  assign(v_FAB8, 'INSTALL.TRM');
  assign(v_FB68, 'INSTALL.DAT');
  {$I-} reset(v_FAB8); reset(v_FB68); {$I+}
  v_00EE := iores = 0;
  IF v_00EE THEN
    FOR v_E670 := 1 TO maxterm DO
      read(v_FAB8, v_F305[v_E670])
  ELSE
    proc_71FA;
  REPEAT
    write('Input file name (RETURN for PPAS.COM)? ');
    buflen := 14;
    readln(v_E6E0);
    v_E6E0 := proc_1F4D(v_E6E0);
    writeln;
    IF (v_E6E0 = '') OR (len(v_E6E0) = 2) AND (v_E6E0[2] = ':') THEN
      v_E6E0 := v_E6E0 + 'PPAS';
    IF pos('.', v_E6E0) = 0 THEN
      v_E6E0 := v_E6E0 + '.COM';
    assign(v_FC48, v_E6E0);
    {$I-} reset(v_FC48) {$I+};
    v_E670 := iores;
    IF v_E670 <> 0 THEN
    BEGIN
      writeln('That file does not exist. Please specify another filename.');
      writeln('You may insert another disk if you wish.');
      writeln;
      proc_resetdisks;
    END;
  UNTIL v_E670 = 0;
  proc_7966;
  REPEAT
    writeln('INSTALL PROGRAM MAIN MENU:');
    writeln;
    writeln('1. Load a standard configuration');
    writeln('2. Edit configuration parameters');
    writeln('3. Save a standard configuration');
    writeln;
    write('CURRENT CONFIGURATION: ');
    IF v_F805.termname <> '' THEN
      writeln(v_F805.termname)
    ELSE
      writeln('No terminal selected');
    writeln;
    v_E6AC := proc_2516('Function(1-3), Exit(X), Help(Y)', ['1'..'3', 'X', 'Y']);
    CASE v_E6AC OF
      '1': proc_773B(true);
      '2': proc_7051;
      '3': proc_773B(false);
      'Y': proc_7A8B;
    END;
  UNTIL v_E6AC = 'X';
  write('Save configuration in ', v_E6E0, ' (YES/NO)? ');
  IF proc_2460 <> 0 THEN
    proc_7A14;
  close(v_FC48);
  IF v_00EE THEN
  BEGIN
    close(v_FAB8);
    close(v_FB68);
  END;
END.
