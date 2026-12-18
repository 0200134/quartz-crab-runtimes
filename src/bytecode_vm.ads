pragma SPARK_Mode (On);

package Bytecode_VM is
   Max_Program_Length : constant := 256;
   Max_Stack_Depth    : constant := 64;

   subtype Byte is Natural range 0 .. 255;
   subtype Program_Length is Natural range 0 .. Max_Program_Length;
   subtype Stack_Depth is Natural range 0 .. Max_Stack_Depth;

   type Program is array (Positive range 1 .. Max_Program_Length) of Byte;
   type Java_Int is mod 2 ** 32 with Size => 32;

   type Execution_Status is
     (Success,
      Invalid_Program,
      Stack_Underflow,
      Stack_Overflow);

   procedure Execute
     (Code   : in Program;
      Length : in Program_Length;
      Status : out Execution_Status;
      Result : out Java_Int);
end Bytecode_VM;
