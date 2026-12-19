with Bytecode_VM;
with Interfaces;

package body Quartz_C_API is
   use type Interfaces.C.int;
   use type Interfaces.Integer_64;
   use type Bytecode_VM.Execution_Status;

   function Execute
     (Code : Byte_Array;
      Length : Interfaces.C.int;
      Result : access Interfaces.C.int) return Interfaces.C.int
   is
      Program : Bytecode_VM.Program := [others => 0];
      Status  : Bytecode_VM.Execution_Status;
      Value   : Bytecode_VM.Java_Int;
      Signed_Value : Interfaces.Integer_64;
   begin
      if Result = null then
         return 100;
      end if;
      Result.all := 0;
      if Length < 0 or else Length > Bytecode_VM.Max_Program_Length then
         return 100;
      end if;
      for I in 1 .. Natural (Length) loop
         Program (I) := Natural (Code (Interfaces.C.size_t (I - 1)));
      end loop;
      Bytecode_VM.Execute
        (Program, Bytecode_VM.Program_Length (Length), Status, Value);
      if Status = Bytecode_VM.Success then
         Signed_Value := Interfaces.Integer_64 (Value);
         if Signed_Value >= 2 ** 31 then
            Signed_Value := Signed_Value - 2 ** 32;
         end if;
         Result.all := Interfaces.C.int (Signed_Value);
      end if;
      return Interfaces.C.int (Bytecode_VM.Execution_Status'Pos (Status));
   exception
      when others =>
         return 101;
   end Execute;
end Quartz_C_API;
