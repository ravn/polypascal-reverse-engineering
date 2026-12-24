program biuport;
begin
  port[$46] := $FF;
  writeln(port[$46]);
end.
