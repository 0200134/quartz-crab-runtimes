pragma SPARK_Mode (On);

package body Bytecode_VM is
   type Operand_Stack is array (Positive range 1 .. Max_Stack_Depth) of Java_Int;

   procedure Execute
     (Code   : in Program;
      Length : in Program_Length;
      Status : out Execution_Status;
      Result : out Java_Int)
   is
      Stack    : Operand_Stack := [others => 0];
      SP       : Stack_Depth := 0;
      PC       : Natural range 1 .. Max_Program_Length + 1 := 1;
      Continue : Boolean := True;
      Opcode   : Byte;
      Value    : Java_Int;
      B1      : Byte;
      B2      : Byte;
   begin
      Status := Invalid_Program;
      Result := 0;

      while PC <= Length and Continue loop
         Opcode := Code (PC);
         PC := PC + 1;

         case Opcode is
            when 16#02# .. 16#08# =>
               if SP = Max_Stack_Depth then
                  Status := Stack_Overflow;
                  Continue := False;
               else
                  SP := SP + 1;
                  Stack (SP) := Java_Int (Opcode) - 16#03#;
               end if;

            when 16#10# =>
               if PC > Length then
                  Status := Invalid_Program;
                  Continue := False;
               elsif SP = Max_Stack_Depth then
                  Status := Stack_Overflow;
                  Continue := False;
               else
                  if Code (PC) <= 127 then
                     Value := Java_Int (Code (PC));
                  else
                     Value := Java_Int (Code (PC)) - 256;
                  end if;
                  PC := PC + 1;
                  SP := SP + 1;
                  Stack (SP) := Value;
               end if;

            when 16#11# =>
               if PC + 1 > Length then
                  Status := Invalid_Program;
                  Continue := False;
               elsif SP = Max_Stack_Depth then
                  Status := Stack_Overflow;
                  Continue := False;
               else
                  B1 := Code (PC);
                  B2 := Code (PC + 1);
                  PC := PC + 2;
                  SP := SP + 1;
                  Value := Java_Int (B1) * 256 + Java_Int (B2);
                  if Value >= 16#8000# then
                     Value := Value - 65536;
                  end if;
                  Stack (SP) := Value;
               end if;

            when 16#60# | 16#64# | 16#68# =>
               if SP < 2 then
                  Status := Stack_Underflow;
                  Continue := False;
               else
                  case Opcode is
                     when 16#60# =>
                        Stack (SP - 1) := Stack (SP - 1) + Stack (SP);
                     when 16#64# =>
                        Stack (SP - 1) := Stack (SP - 1) - Stack (SP);
                     when 16#68# =>
                        Stack (SP - 1) := Stack (SP - 1) * Stack (SP);
                     when others =>
                        null;
                  end case;
                  SP := SP - 1;
               end if;

            when 16#AC# =>
               if SP = 0 then
                  Status := Stack_Underflow;
               elsif SP /= 1 then
                  Status := Invalid_Program;
               else
                  Result := Stack (SP);
                  Status := Success;
               end if;
               Continue := False;

            when others =>
               Status := Invalid_Program;
               Continue := False;
         end case;
      end loop;
   end Execute;
end Bytecode_VM;
