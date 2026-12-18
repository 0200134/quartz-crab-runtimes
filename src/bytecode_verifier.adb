pragma SPARK_Mode (On);

package body Bytecode_Verifier is
   type Instruction_Boundary is array (Positive range 1 .. Max_Program_Length)
     of Boolean;
   type Queue is array (Positive range 1 .. Max_Program_Length) of Natural;
   type Stack_Depths is array (Positive range 1 .. Max_Program_Length)
     of Stack_Depth;
   type Visited_State is array (Positive range 1 .. Max_Program_Length)
     of Boolean;

   procedure Verify
     (Code   : in Program;
      Length : in Program_Length;
      Status : out Verification_Status)
   is
      Boundaries : Instruction_Boundary := [others => False];
      Work       : Queue := [others => 0];
      In_Depth   : Stack_Depths := [others => 0];
      Seen       : Visited_State := [others => False];
      Head       : Natural range 0 .. Max_Program_Length := 0;
      Tail       : Natural range 0 .. Max_Program_Length := 0;
      PC         : Natural;
      Opcode     : Byte;
      Next_PC    : Natural;
      SP         : Stack_Depth;
      Offset     : Integer;
      Target     : Integer;
      B1         : Byte;
      B2         : Byte;
   begin
      Status := Valid;

      if Length = 0 then
         Status := Invalid_Length;
         return;
      end if;

      PC := 1;
      while PC <= Length loop
         Opcode := Code (PC);
         Boundaries (PC) := True;

         case Opcode is
            when 16#02# .. 16#08# | 16#AC# | 16#60# | 16#64# | 16#68# =>
               PC := PC + 1;

            when 16#10# =>
               if PC + 1 > Length then
                  Status := Truncated_Instruction;
                  return;
               end if;
               PC := PC + 2;

            when 16#11# =>
               if PC + 2 > Length then
                  Status := Truncated_Instruction;
                  return;
               end if;
               PC := PC + 3;

            when 16#99# .. 16#A7# =>
               if PC + 2 > Length then
                  Status := Truncated_Instruction;
                  return;
               end if;
               PC := PC + 3;

            when others =>
               Status := Unsupported_Instruction;
               return;
         end case;
      end loop;

      Tail := 1;
      Work (Tail) := 1;
      In_Depth (1) := 0;
      Seen (1) := True;

      while Head < Tail loop
         Head := Head + 1;
         PC := Work (Head);
         SP := In_Depth (PC);
         Opcode := Code (PC);

         case Opcode is
            when 16#02# .. 16#08# =>
               if SP = Max_Stack_Depth then
                  Status := Stack_Overflow;
                  return;
               end if;
               SP := SP + 1;
               Next_PC := PC + 1;

            when 16#10# =>
               if SP = Max_Stack_Depth then
                  Status := Stack_Overflow;
                  return;
               end if;
               SP := SP + 1;
               Next_PC := PC + 2;

            when 16#11# =>
               if SP = Max_Stack_Depth then
                  Status := Stack_Overflow;
                  return;
               end if;
               SP := SP + 1;
               Next_PC := PC + 3;

            when 16#60# | 16#64# | 16#68# =>
               if SP < 2 then
                  Status := Stack_Underflow;
                  return;
               end if;
               SP := SP - 1;
               Next_PC := PC + 1;

            when 16#AC# =>
               if SP /= 1 then
                  if SP = 0 then
                     Status := Stack_Underflow;
                  else
                     Status := Stack_Depth_Mismatch;
                  end if;
                  return;
               end if;
               Next_PC := Length + 1;

            when 16#99# .. 16#9E# =>
               if SP < 1 then
                  Status := Stack_Underflow;
                  return;
               end if;
               SP := SP - 1;
               Next_PC := PC + 3;

               B1 := Code (PC + 1);
               B2 := Code (PC + 2);
               Offset := Integer (B1) * 256 + Integer (B2);
               if Offset >= 16#8000# then
                  Offset := Offset - 65536;
               end if;
               Target := PC + Offset;
               if (Target < 1 or Target > Length)
                 or else (not Boundaries (Target))
               then
                  Status := Invalid_Branch;
                  return;
               end if;
               if Seen (Target) then
                  if In_Depth (Target) /= SP then
                     Status := Stack_Depth_Mismatch;
                     return;
                  end if;
               else
                  In_Depth (Target) := SP;
                  Seen (Target) := True;
                  Tail := Tail + 1;
                  Work (Tail) := Target;
               end if;

            when 16#9F# .. 16#A4# =>
               if SP < 2 then
                  Status := Stack_Underflow;
                  return;
               end if;
               SP := SP - 2;
               Next_PC := PC + 3;

               B1 := Code (PC + 1);
               B2 := Code (PC + 2);
               Offset := Integer (B1) * 256 + Integer (B2);
               if Offset >= 16#8000# then
                  Offset := Offset - 65536;
               end if;
               Target := PC + Offset;
               if (Target < 1 or Target > Length)
                 or else (not Boundaries (Target))
               then
                  Status := Invalid_Branch;
                  return;
               end if;
               if Seen (Target) then
                  if In_Depth (Target) /= SP then
                     Status := Stack_Depth_Mismatch;
                     return;
                  end if;
               else
                  In_Depth (Target) := SP;
                  Seen (Target) := True;
                  Tail := Tail + 1;
                  Work (Tail) := Target;
               end if;

            when 16#A7# =>
               B1 := Code (PC + 1);
               B2 := Code (PC + 2);
               Offset := Integer (B1) * 256 + Integer (B2);
               if Offset >= 16#8000# then
                  Offset := Offset - 65536;
               end if;
               Target := PC + Offset;
               if (Target < 1 or Target > Length)
                 or else (not Boundaries (Target))
               then
                  Status := Invalid_Branch;
                  return;
               end if;
               if Seen (Target) then
                  if In_Depth (Target) /= SP then
                     Status := Stack_Depth_Mismatch;
                     return;
                  end if;
               else
                  In_Depth (Target) := SP;
                  Seen (Target) := True;
                  Tail := Tail + 1;
                  Work (Tail) := Target;
               end if;
               Next_PC := Length + 1;

            when others =>
               Status := Unsupported_Instruction;
               return;
         end case;

         if Opcode /= 16#A7# and Next_PC <= Length then
            if Seen (Next_PC) then
               if In_Depth (Next_PC) /= SP then
                  Status := Stack_Depth_Mismatch;
                  return;
               end if;
            else
               In_Depth (Next_PC) := SP;
               Seen (Next_PC) := True;
               Tail := Tail + 1;
               if Tail <= Max_Program_Length then
                  Work (Tail) := Next_PC;
               else
                  Status := Stack_Overflow;
                  return;
               end if;
            end if;
         end if;
      end loop;
   end Verify;
end Bytecode_Verifier;
