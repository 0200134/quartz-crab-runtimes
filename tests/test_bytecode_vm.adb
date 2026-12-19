with Bytecode_VM;
with Bytecode_Verifier;
with Class_File_Reader;
with Ada.Text_IO;
with Interfaces.C;
with Quartz_C_API;

procedure Test_Bytecode_VM is
   use Bytecode_VM;
   use Bytecode_Verifier;
   use Class_File_Reader;
   use Ada.Text_IO;

   Code   : Program := [others => 0];
   Status : Execution_Status;
   Result : Java_Int;
   Methods : Method_Table := [others => <>];
   Class_Image : Class_File_Bytes := [others => 0];
   Parsed_CP : Parsed_Constant_Pool;
   Class_Status : Parse_Status;
   C_Code : Quartz_C_API.Byte_Array := [others => 0];
   C_Result : aliased Interfaces.C.int := 0;
   C_Status : Interfaces.C.int;
   use type Interfaces.C.int;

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

   procedure Check_Methods
     (Count            : Method_Count;
      Entry_Method     : Method_Index;
      Expected_Status  : Execution_Status;
      Expected_Result  : Java_Int)
   is
   begin
      Execute_Methods
        (Methods, Count, Entry_Method, Status, Result);
      if Status /= Expected_Status or else Result /= Expected_Result then
         raise Program_Error with "method-frame VM test failed";
      end if;
   end Check_Methods;

   procedure Check_Class_File
     (Length          : Class_File_Length;
      Expected_Status : Parse_Status)
   is
   begin
      Parse_Constant_Pool
        (Class_Image, Length, Parsed_CP, Class_Status);
      if Class_Status /= Expected_Status then
         raise Program_Error with "class-file parser test failed";
      end if;
   end Check_Class_File;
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

   --  Pass two integer arguments through invokestatic into separate locals.
   Methods := [others => <>];
   Methods (1).Code (1 .. 8) :=
     [16#10#, 16#07#, 16#10#, 16#09#, 16#B8#, 16#00#, 16#02#, 16#AC#];
   Methods (1).Length := 8;
   Methods (2).Code (1 .. 4) :=
     [16#1A#, 16#1B#, 16#60#, 16#AC#];
   Methods (2).Length := 4;
   Methods (2).Local_Variables := 2;
   Methods (2).Argument_Count := 2;
   Check_Methods (2, 1, Success, 16);

   --  Nested calls preserve each method's locals and operand stack.
   Methods := [others => <>];
   Methods (1).Code (1 .. 6) :=
     [16#10#, 16#0A#, 16#B8#, 16#00#, 16#02#, 16#AC#];
   Methods (1).Length := 6;
   Methods (2).Code (1 .. 5) :=
     [16#1A#, 16#B8#, 16#00#, 16#03#, 16#AC#];
   Methods (2).Length := 5;
   Methods (2).Local_Variables := 1;
   Methods (2).Argument_Count := 1;
   Methods (3).Code (1 .. 4) :=
     [16#1A#, 16#10#, 16#02#, 16#68#];
   Methods (3).Code (5) := 16#AC#;
   Methods (3).Length := 5;
   Methods (3).Local_Variables := 1;
   Methods (3).Argument_Count := 1;
   Check_Methods (3, 1, Success, 20);

   --  Generic iload/istore addresses locals beyond the shorthand opcodes.
   Methods := [others => <>];
   Methods (1).Code (1 .. 6) :=
     [16#10#, 16#09#, 16#B8#, 16#00#, 16#02#, 16#AC#];
   Methods (1).Length := 6;
   Methods (2).Code (1 .. 7) :=
     [16#1A#, 16#10#, 16#02#, 16#68#, 16#36#, 16#01#, 16#15#];
   Methods (2).Code (8) := 16#01#;
   Methods (2).Code (9) := 16#AC#;
   Methods (2).Length := 9;
   Methods (2).Local_Variables := 2;
   Methods (2).Argument_Count := 1;
   Check_Methods (2, 1, Success, 18);

   --  A void callee returns to a void entry method.
   Methods := [others => <>];
   Methods (1).Code (1 .. 4) := [16#B8#, 16#00#, 16#02#, 16#B1#];
   Methods (1).Length := 4;
   Methods (1).Returns_Value := False;
   Methods (2).Code (1) := 16#B1#;
   Methods (2).Length := 1;
   Methods (2).Returns_Value := False;
   Check_Methods (2, 1, Success, 0);

   --  Unknown method identifiers and invalid local indices are rejected.
   Methods := [others => <>];
   Methods (1).Code (1 .. 4) := [16#B8#, 16#00#, 16#02#, 16#AC#];
   Methods (1).Length := 4;
   Check_Methods (1, 1, Invalid_Method, 0);

   --  A call with too few arguments fails without creating a callee frame.
   Methods := [others => <>];
   Methods (1).Code (1 .. 4) := [16#B8#, 16#00#, 16#02#, 16#AC#];
   Methods (1).Length := 4;
   Methods (2).Code (1 .. 2) := [16#1A#, 16#AC#];
   Methods (2).Length := 2;
   Methods (2).Local_Variables := 1;
   Methods (2).Argument_Count := 1;
   Check_Methods (2, 1, Stack_Underflow, 0);

   Methods := [others => <>];
   Methods (1).Code (1 .. 2) := [16#1A#, 16#AC#];
   Methods (1).Length := 2;
   Check_Methods (1, 1, Invalid_Local_Access, 0);

   --  A value return from a void method is rejected.
   Methods := [others => <>];
   Methods (1).Code (1 .. 2) := [16#03#, 16#AC#];
   Methods (1).Length := 2;
   Methods (1).Returns_Value := False;
   Check_Methods (1, 1, Return_Type_Mismatch, 0);

   --  Recursive calls stop at the bounded frame limit.
   Methods := [others => <>];
   Methods (1).Code (1 .. 3) := [16#B8#, 16#00#, 16#01#];
   Methods (1).Length := 3;
   Check_Methods (1, 1, Frame_Overflow, 0);

   --  Parse a minimal class header and linked UTF8/Class/NameAndType/Methodref
   --  constant pool. The returned offset points to access_flags.
   Class_Image (1 .. 10) :=
     [16#CA#, 16#FE#, 16#BA#, 16#BE#, 0, 0, 0, 61, 0, 7];
   Class_Image (11 .. 14) := [1, 0, 1, 16#43#];
   Class_Image (15 .. 17) := [7, 0, 1];
   Class_Image (18 .. 21) := [1, 0, 1, 16#6D#];
   Class_Image (22 .. 27) := [1, 0, 3, 16#28#, 16#29#, 16#56#];
   Class_Image (28 .. 32) := [12, 0, 3, 0, 4];
   Class_Image (33 .. 37) := [10, 0, 2, 0, 5];
   Check_Class_File (37, Success);
   if Parsed_CP.Major_Version /= 61
     or else Parsed_CP.Count /= 7
     or else Parsed_CP.Entries (6).Kind /= Method_Reference
     or else Parsed_CP.Next_Offset /= 38
   then
      raise Program_Error with "class-file constant-pool result mismatch";
   end if;

   --  Malformed references and truncated data are rejected.
   Class_Image (35) := 1;
   Check_Class_File (37, Invalid_Constant_Reference);
   Class_Image (35) := 2;
   Check_Class_File (36, Truncated_Input);

   Class_Image (1) := 0;
   Check_Class_File (37, Invalid_Magic);
   Class_Image (1) := 16#CA#;
   Class_Image (11) := 14;
   Check_Class_File (37, Unsupported_Constant_Tag);

   --  Long constants consume and reserve two constant-pool slots.
   Class_Image := [others => 0];
   Class_Image (1 .. 10) :=
     [16#CA#, 16#FE#, 16#BA#, 16#BE#, 0, 0, 0, 61, 0, 3];
   Class_Image (11 .. 19) :=
     [5, 0, 0, 0, 1, 0, 0, 0, 2];
   Check_Class_File (19, Success);
   if Parsed_CP.Entries (1).Kind /= Long_Constant
     or else Parsed_CP.Entries (2).Kind /= Reserved_Slot
     or else Parsed_CP.Next_Offset /= 20
   then
      raise Program_Error with "wide constant-pool slot handling failed";
   end if;

   --  Version and configured constant-pool bounds fail explicitly.
   Class_Image (7 .. 8) := [0, 44];
   Check_Class_File (19, Unsupported_Version);
   Class_Image (7 .. 8) := [0, 61];
   Class_Image (9 .. 10) := [0, 129];
   Check_Class_File (19, Unsupported_Constant_Pool_Size);

   C_Code (0 .. 1) := [16#02#, 16#AC#];
   C_Status := Quartz_C_API.Execute (C_Code, 2, C_Result'Access);
   if C_Status /= 0 or else C_Result /= -1 then
      raise Program_Error with "C interface signed result failed";
   end if;
   C_Status := Quartz_C_API.Execute (C_Code, 257, C_Result'Access);
   if C_Status /= 100 then
      raise Program_Error with "C interface length limit failed";
   end if;

   Put_Line ("Bytecode_VM tests passed");
end Test_Bytecode_VM;
