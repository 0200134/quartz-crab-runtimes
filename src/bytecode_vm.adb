pragma SPARK_Mode (On);

package body Bytecode_VM is
   type Operand_Stack is array (Positive range 1 .. Max_Stack_Depth) of Java_Int;
   type Local_Store is array (Positive range 1 .. Max_Local_Count) of Java_Int;

   type Frame is record
      Method : Method_Index := 1;
      PC     : Natural range 1 .. Max_Program_Length + 1 := 1;
      SP     : Stack_Depth := 0;
      Stack  : Operand_Stack := [others => 0];
      Locals : Local_Store := [others => 0];
   end record;

   type Frame_Stack is array (Positive range 1 .. Max_Call_Depth) of Frame;

   procedure Execute
     (Code   : in Program;
      Length : in Program_Length;
      Status : out Execution_Status;
      Result : out Java_Int)
   is
      Methods : Method_Table := [others => <>];
   begin
      if Length = 0 then
         Status := Invalid_Program;
         Result := 0;
         return;
      end if;

      Methods (1).Code := Code;
      Methods (1).Length := Length;
      Execute_Methods (Methods, 1, 1, Status, Result);
   end Execute;

   procedure Execute_Methods
     (Methods      : in Method_Table;
      Count        : in Method_Count;
      Entry_Method : in Method_Index;
      Status       : out Execution_Status;
      Result       : out Java_Int)
   is
      Frames       : Frame_Stack;
      Frame_Pointer : Natural range 1 .. Max_Call_Depth := 1;
      Current      : Method_Index;
      Opcode       : Byte;
      B1           : Byte;
      B2           : Byte;
      Method_Id    : Natural;
      Value        : Java_Int;
      Argument     : Natural;
      Caller_SP    : Stack_Depth;
      Continue     : Boolean := True;
   begin
      Status := Invalid_Method;
      Result := 0;

      if Count = 0 or else Entry_Method > Count then
         return;
      end if;

      for I in 1 .. Count loop
         if Methods (I).Length = 0
           or else Methods (I).Argument_Count > Methods (I).Local_Variables
         then
            return;
         end if;
      end loop;

      if Methods (Entry_Method).Argument_Count /= 0 then
         return;
      end if;

      Frames (1).Method := Entry_Method;
      Frames (1).PC := 1;
      Frames (1).SP := 0;

      while Continue loop
         Current := Frames (Frame_Pointer).Method;
         if Frames (Frame_Pointer).PC > Methods (Current).Length then
            Status := Invalid_Program;
            Continue := False;
         else
            Opcode := Methods (Current).Code (Frames (Frame_Pointer).PC);
            Frames (Frame_Pointer).PC :=
              Frames (Frame_Pointer).PC + 1;

            case Opcode is
               when 16#02# .. 16#08# =>
                  if Frames (Frame_Pointer).SP = Max_Stack_Depth then
                     Status := Stack_Overflow;
                     Continue := False;
                  else
                     Frames (Frame_Pointer).SP :=
                       Frames (Frame_Pointer).SP + 1;
                     Frames (Frame_Pointer).Stack
                       (Frames (Frame_Pointer).SP) :=
                         Java_Int (Opcode) - 16#03#;
                  end if;

               when 16#10# =>
                  if Frames (Frame_Pointer).PC > Methods (Current).Length then
                     Status := Invalid_Program;
                     Continue := False;
                  elsif Frames (Frame_Pointer).SP = Max_Stack_Depth then
                     Status := Stack_Overflow;
                     Continue := False;
                  else
                     B1 := Methods (Current).Code
                       (Frames (Frame_Pointer).PC);
                     Frames (Frame_Pointer).PC :=
                       Frames (Frame_Pointer).PC + 1;
                     if B1 <= 127 then
                        Value := Java_Int (B1);
                     else
                        Value := Java_Int (B1) - 256;
                     end if;
                     Frames (Frame_Pointer).SP :=
                       Frames (Frame_Pointer).SP + 1;
                     Frames (Frame_Pointer).Stack
                       (Frames (Frame_Pointer).SP) := Value;
                  end if;

               when 16#11# =>
                  if Frames (Frame_Pointer).PC + 1
                    > Methods (Current).Length
                  then
                     Status := Invalid_Program;
                     Continue := False;
                  elsif Frames (Frame_Pointer).SP = Max_Stack_Depth then
                     Status := Stack_Overflow;
                     Continue := False;
                  else
                     B1 := Methods (Current).Code
                       (Frames (Frame_Pointer).PC);
                     B2 := Methods (Current).Code
                       (Frames (Frame_Pointer).PC + 1);
                     Frames (Frame_Pointer).PC :=
                       Frames (Frame_Pointer).PC + 2;
                     Value := Java_Int (B1) * 256 + Java_Int (B2);
                     if Value >= 16#8000# then
                        Value := Value - 65536;
                     end if;
                     Frames (Frame_Pointer).SP :=
                       Frames (Frame_Pointer).SP + 1;
                     Frames (Frame_Pointer).Stack
                       (Frames (Frame_Pointer).SP) := Value;
                  end if;

               when 16#15# | 16#36# =>
                  if Frames (Frame_Pointer).PC
                    > Methods (Current).Length
                  then
                     Status := Invalid_Program;
                     Continue := False;
                  else
                     B1 := Methods (Current).Code
                       (Frames (Frame_Pointer).PC);
                     Frames (Frame_Pointer).PC :=
                       Frames (Frame_Pointer).PC + 1;
                     if B1 >= Methods (Current).Local_Variables then
                        Status := Invalid_Local_Access;
                        Continue := False;
                     elsif Opcode = 16#15# then
                        if Frames (Frame_Pointer).SP = Max_Stack_Depth then
                           Status := Stack_Overflow;
                           Continue := False;
                        else
                           Frames (Frame_Pointer).SP :=
                             Frames (Frame_Pointer).SP + 1;
                           Frames (Frame_Pointer).Stack
                             (Frames (Frame_Pointer).SP) :=
                               Frames (Frame_Pointer).Locals
                                 (Natural (B1) + 1);
                        end if;
                     elsif Frames (Frame_Pointer).SP = 0 then
                        Status := Stack_Underflow;
                        Continue := False;
                     else
                        Frames (Frame_Pointer).Locals (Natural (B1) + 1) :=
                          Frames (Frame_Pointer).Stack
                            (Frames (Frame_Pointer).SP);
                        Frames (Frame_Pointer).SP :=
                          Frames (Frame_Pointer).SP - 1;
                     end if;
                  end if;

               when 16#1A# .. 16#1D# =>
                  Argument := Natural (Opcode - 16#1A#);
                  if Argument >= Methods (Current).Local_Variables then
                     Status := Invalid_Local_Access;
                     Continue := False;
                  elsif Frames (Frame_Pointer).SP = Max_Stack_Depth then
                     Status := Stack_Overflow;
                     Continue := False;
                  else
                     Frames (Frame_Pointer).SP :=
                       Frames (Frame_Pointer).SP + 1;
                     Frames (Frame_Pointer).Stack
                       (Frames (Frame_Pointer).SP) :=
                         Frames (Frame_Pointer).Locals (Argument + 1);
                  end if;

               when 16#3B# .. 16#3E# =>
                  Argument := Natural (Opcode - 16#3B#);
                  if Argument >= Methods (Current).Local_Variables then
                     Status := Invalid_Local_Access;
                     Continue := False;
                  elsif Frames (Frame_Pointer).SP = 0 then
                     Status := Stack_Underflow;
                     Continue := False;
                  else
                     Frames (Frame_Pointer).Locals (Argument + 1) :=
                       Frames (Frame_Pointer).Stack
                         (Frames (Frame_Pointer).SP);
                     Frames (Frame_Pointer).SP :=
                       Frames (Frame_Pointer).SP - 1;
                  end if;

               when 16#60# | 16#64# | 16#68# =>
                  if Frames (Frame_Pointer).SP < 2 then
                     Status := Stack_Underflow;
                     Continue := False;
                  else
                     Caller_SP := Frames (Frame_Pointer).SP;
                     case Opcode is
                        when 16#60# =>
                           Frames (Frame_Pointer).Stack (Caller_SP - 1) :=
                             Frames (Frame_Pointer).Stack (Caller_SP - 1)
                               + Frames (Frame_Pointer).Stack (Caller_SP);
                        when 16#64# =>
                           Frames (Frame_Pointer).Stack (Caller_SP - 1) :=
                             Frames (Frame_Pointer).Stack (Caller_SP - 1)
                               - Frames (Frame_Pointer).Stack (Caller_SP);
                        when 16#68# =>
                           Frames (Frame_Pointer).Stack (Caller_SP - 1) :=
                             Frames (Frame_Pointer).Stack (Caller_SP - 1)
                               * Frames (Frame_Pointer).Stack (Caller_SP);
                        when others =>
                           null;
                     end case;
                     Frames (Frame_Pointer).SP := Caller_SP - 1;
                  end if;

               when 16#B8# =>
                  if Frames (Frame_Pointer).PC + 1
                    > Methods (Current).Length
                  then
                     Status := Invalid_Program;
                     Continue := False;
                  elsif Frame_Pointer = Max_Call_Depth then
                     Status := Frame_Overflow;
                     Continue := False;
                  else
                     B1 := Methods (Current).Code
                       (Frames (Frame_Pointer).PC);
                     B2 := Methods (Current).Code
                       (Frames (Frame_Pointer).PC + 1);
                     Frames (Frame_Pointer).PC :=
                       Frames (Frame_Pointer).PC + 2;
                     Method_Id := Natural (B1) * 256 + Natural (B2);

                     if Method_Id = 0 or else Method_Id > Count then
                        Status := Invalid_Method;
                        Continue := False;
                     elsif Frames (Frame_Pointer).SP
                       < Methods (Method_Id).Argument_Count
                     then
                        Status := Stack_Underflow;
                        Continue := False;
                     else
                        Caller_SP := Frames (Frame_Pointer).SP;
                        Argument := Natural
                          (Methods (Method_Id).Argument_Count);
                        Frame_Pointer := Frame_Pointer + 1;
                        Frames (Frame_Pointer).Method :=
                          Method_Index (Method_Id);
                        Frames (Frame_Pointer).PC := 1;
                        Frames (Frame_Pointer).SP := 0;
                        Frames (Frame_Pointer).Stack := [others => 0];
                        Frames (Frame_Pointer).Locals := [others => 0];
                        for I in 1 .. Argument loop
                           Frames (Frame_Pointer).Locals (I) :=
                             Frames (Frame_Pointer - 1).Stack
                               (Caller_SP - Stack_Depth (Argument) + I);
                        end loop;
                        Frames (Frame_Pointer - 1).SP :=
                          Caller_SP - Stack_Depth (Argument);
                     end if;
                  end if;

               when 16#AC# =>
                  if not Methods (Current).Returns_Value then
                     Status := Return_Type_Mismatch;
                     Continue := False;
                  elsif Frames (Frame_Pointer).SP = 0 then
                     Status := Stack_Underflow;
                     Continue := False;
                  elsif Frames (Frame_Pointer).SP /= 1 then
                     Status := Invalid_Program;
                     Continue := False;
                  else
                     Value := Frames (Frame_Pointer).Stack
                       (Frames (Frame_Pointer).SP);
                     if Frame_Pointer = 1 then
                        Result := Value;
                        Status := Success;
                        Continue := False;
                     else
                        Frame_Pointer := Frame_Pointer - 1;
                        if Frames (Frame_Pointer).SP = Max_Stack_Depth then
                           Status := Stack_Overflow;
                           Continue := False;
                        else
                           Frames (Frame_Pointer).SP :=
                             Frames (Frame_Pointer).SP + 1;
                           Frames (Frame_Pointer).Stack
                             (Frames (Frame_Pointer).SP) := Value;
                        end if;
                     end if;
                  end if;

               when 16#B1# =>
                  if Methods (Current).Returns_Value then
                     Status := Return_Type_Mismatch;
                     Continue := False;
                  elsif Frames (Frame_Pointer).SP /= 0 then
                     Status := Invalid_Program;
                     Continue := False;
                  elsif Frame_Pointer = 1 then
                     Status := Success;
                     Continue := False;
                  else
                     Frame_Pointer := Frame_Pointer - 1;
                  end if;

               when others =>
                  Status := Invalid_Program;
                  Continue := False;
            end case;
         end if;
      end loop;
   end Execute_Methods;
end Bytecode_VM;
