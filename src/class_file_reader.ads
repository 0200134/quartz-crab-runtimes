pragma SPARK_Mode (On);

with Bytecode_VM;

package Class_File_Reader is
   Max_Class_File_Size        : constant := 4_096;
   Max_Constant_Pool_Count    : constant := 128;

   subtype Class_File_Length is Natural range 0 .. Max_Class_File_Size;
   subtype Constant_Pool_Count is Natural range 1 .. Max_Constant_Pool_Count;
   subtype Constant_Pool_Slot is Positive range 1 .. Max_Constant_Pool_Count - 1;
   subtype Class_File_Offset is Natural range 0 .. Max_Class_File_Size + 1;
   subtype U2_Value is Natural range 0 .. 65_535;
   subtype Constant_Pool_Reference is Natural range 0 .. 65_535;

   type Class_File_Bytes is
     array (Positive range 1 .. Max_Class_File_Size) of Bytecode_VM.Byte;

   type Constant_Kind is
     (Unused,
      Utf8,
      Integer_Constant,
      Float_Constant,
      Long_Constant,
      Double_Constant,
      Class_Constant,
      String_Constant,
      Field_Reference,
      Method_Reference,
      Interface_Method_Reference,
      Name_And_Type,
      Reserved_Slot);

   type Constant_Pool_Entry is record
      Kind        : Constant_Kind := Unused;
      First_Ref   : Constant_Pool_Reference := 0;
      Second_Ref  : Constant_Pool_Reference := 0;
      High_Bits   : Bytecode_VM.Java_Int := 0;
      Low_Bits    : Bytecode_VM.Java_Int := 0;
      Utf8_Offset : Class_File_Offset := 0;
      Utf8_Length : U2_Value := 0;
   end record;

   type Constant_Pool is
     array (Constant_Pool_Slot) of Constant_Pool_Entry;

   type Parsed_Constant_Pool is record
      Minor_Version : U2_Value := 0;
      Major_Version : U2_Value := 0;
      Count         : Constant_Pool_Count := 1;
      Entries       : Constant_Pool := [others => <>];
      Next_Offset   : Class_File_Offset := 1;
   end record;

   type Parse_Status is
     (Success,
      Truncated_Input,
      Invalid_Magic,
      Unsupported_Version,
      Invalid_Constant_Pool_Count,
      Unsupported_Constant_Pool_Size,
      Unsupported_Constant_Tag,
      Invalid_Constant_Reference);

   procedure Parse_Constant_Pool
     (Image  : in Class_File_Bytes;
      Length : in Class_File_Length;
      Parsed : out Parsed_Constant_Pool;
      Status : out Parse_Status);
end Class_File_Reader;
