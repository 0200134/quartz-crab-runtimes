with Interfaces.C;

package Quartz_C_API is
   type Byte_Array is
     array (Interfaces.C.size_t range 0 .. 255) of Interfaces.C.unsigned_char
     with Convention => C;

   function Execute
     (Code : Byte_Array;
      Length : Interfaces.C.int;
      Result : access Interfaces.C.int) return Interfaces.C.int
     with Export, Convention => C, External_Name => "quartz_execute";
end Quartz_C_API;
