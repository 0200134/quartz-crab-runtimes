pragma SPARK_Mode (On);

package Bytecode_VM is
   Max_Program_Length : constant := 256;
   Max_Stack_Depth    : constant := 64;
   Max_Local_Count    : constant := 16;
   Max_Method_Count   : constant := 16;
   Max_Call_Depth     : constant := 16;

   subtype Byte is Natural range 0 .. 255;
   subtype Program_Length is Natural range 0 .. Max_Program_Length;
   subtype Stack_Depth is Natural range 0 .. Max_Stack_Depth;
   subtype Local_Count is Natural range 0 .. Max_Local_Count;
   subtype Method_Count is Natural range 0 .. Max_Method_Count;
   subtype Method_Index is Positive range 1 .. Max_Method_Count;

   type Program is array (Positive range 1 .. Max_Program_Length) of Byte;
   type Java_Int is mod 2 ** 32 with Size => 32;

   type Method_Definition is record
      Code            : Program := [others => 0];
      Length          : Program_Length := 0;
      Local_Variables : Local_Count := 0;
      Argument_Count  : Local_Count := 0;
      Returns_Value   : Boolean := True;
   end record;

   type Method_Table is
     array (Method_Index range 1 .. Max_Method_Count) of Method_Definition;

   type Execution_Status is
     (Success,
      Invalid_Program,
      Stack_Underflow,
      Stack_Overflow,
      Invalid_Method,
      Invalid_Local_Access,
      Frame_Overflow,
      Return_Type_Mismatch);

   procedure Execute
     (Code   : in Program;
      Length : in Program_Length;
      Status : out Execution_Status;
      Result : out Java_Int);

   procedure Execute_Methods
     (Methods    : in Method_Table;
      Count      : in Method_Count;
      Entry_Method : in Method_Index;
      Status     : out Execution_Status;
      Result     : out Java_Int);
end Bytecode_VM;
