pragma SPARK_Mode (On);

with Bytecode_VM;

package Bytecode_Verifier is
   use Bytecode_VM;

   type Verification_Status is
     (Valid,
      Invalid_Length,
      Truncated_Instruction,
      Unsupported_Instruction,
      Stack_Underflow,
      Stack_Overflow,
      Invalid_Branch,
      Stack_Depth_Mismatch);

   procedure Verify
     (Code   : in Program;
      Length : in Program_Length;
      Status : out Verification_Status);
end Bytecode_Verifier;
