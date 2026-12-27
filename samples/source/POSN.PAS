program POSN;
var s: string[20];
begin
  writeln('T1=',pos('BC','ABCD'));
  writeln('T2=',pos('BD','ABCD'));
  writeln('T3=',pos('AB','AA'));
  writeln('T4=',pos('AB','AAB'));
  writeln('T5=',pos('BC','AAB'));
  writeln('T6=',pos('AB','XABY'));
  writeln('T7=',pos('A','A'));
  writeln('T8=',pos('AB','ABC'));
  writeln('T9=',pos('ABC','ABCABC'));
  writeln('T10=',pos('WORLD','HELLO WORLD'));
  writeln('DONE');
end.