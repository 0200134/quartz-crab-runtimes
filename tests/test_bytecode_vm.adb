with Bytecode_VM;
with Bytecode_Verifier;
with Ada.Text_IO;

procedure Test_Bytecode_VM is
   use Bytecode_VM;
   use Bytecode_Verifier;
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

   procedure Check_Verification
     (Length          : Program_Length;
      Expected_Status : Verification_Status)
   is
      Status : Verification_Status;
   begin
      Verify (Code, Length, Status);
      if Status /= Expected_Status then
         raise Program_Error with "bytecode verifier test failed";
      end if;
   end Check_Verification;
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

   --  sipush: push the signed 16-bit value 42.
   Code := [others => 0];
   Code (1 .. 3) := [16#11#, 16#00#, 16#2A#];
   Code (4) := 16#AC#;
   Check (4, Success, 42);

   --  Linear bytecode is accepted by the structural verifier.
   Code := [others => 0];
   Code (1 .. 5) := [16#08#, 16#11#, 16#00#, 16#06#, 16#60#];
   Code (6) := 16#AC#;
   Check_Verification (6, Valid);

   --  A conditional branch to an instruction boundary is accepted.
   Code := [others => 0];
   Code (1 .. 6) :=
     [16#03#, 16#99#, 16#00#, 16#03#, 16#08#, 16#AC#];
   Check_Verification (6, Valid);

   --  A branch outside the method is rejected.
   Code := [others => 0];
   Code (1 .. 5) :=
     [16#03#, 16#99#, 16#00#, 16#10#, 16#AC#];
   Check_Verification (5, Invalid_Branch);

   --  A value-returning instruction with no operand is rejected.
   Code := [others => 0];
   Code (1) := 16#AC#;
   Check_Verification (1, Stack_Underflow);

   --  Unsupported opcodes are rejected explicitly.
   Code := [others => 0];
   Code (1) := 16#12#;
   Check_Verification (1, Unsupported_Instruction);

   Put_Line ("Bytecode_VM tests passed");
end Test_Bytecode_VM;
