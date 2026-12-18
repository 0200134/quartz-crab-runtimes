with Bytecode_VM;
with Ada.Text_IO;

procedure Test_Bytecode_VM is
   use Bytecode_VM;
   use Ada.Text_IO;

   Code   : Program := [others => 0];
   Status : Execution_Status;
   Result : Java_Int;

   procedure Check
     (Length           : Program_Length;
      Expected_Status  : Execution_Status;
      Expected_Result : Java_Int)
   is
   begin
      Execute (Code, Length, Status, Result);
      if Status /= Expected_Status or else Result /= Expected_Result then
         raise Program_Error with "bytecode VM test failed";
      end if;
   end Check;
begin
   --  5 + 6 = 11
   Code (1 .. 5) := [16#08#, 16#10#, 16#06#, 16#60#, 16#AC#];
   Check (5, Success, 11);

   --  Signed bipush and modular Java int arithmetic: -128 * 2.
   Code := [others => 0];
   Code (1 .. 5) := [16#10#, 16#80#, 16#05#, 16#68#, 16#AC#];
   Check (5, Success, Java_Int (16#FFFF_FF00#));

   --  Addition without two operands is rejected.
   Code := [others => 0];
   Code (1 .. 2) := [16#08#, 16#60#];
   Check (2, Stack_Underflow, 0);

   --  A truncated bipush is rejected.
   Code := [others => 0];
   Code (1) := 16#10#;
   Check (1, Invalid_Program, 0);

   --  The fixed-size operand stack cannot be overfilled.
   Code := [others => 0];
   for I in 1 .. Max_Stack_Depth + 1 loop
      Code (I) := 16#03#;
   end loop;
   Check (Max_Stack_Depth + 1, Stack_Overflow, 0);

   Put_Line ("Bytecode_VM tests passed");
end Test_Bytecode_VM;
