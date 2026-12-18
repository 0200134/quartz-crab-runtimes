pragma SPARK_Mode (On);

package body Class_File_Reader is
   use type Bytecode_VM.Java_Int;

   procedure Parse_Constant_Pool
     (Image  : in Class_File_Bytes;
      Length : in Class_File_Length;
      Parsed : out Parsed_Constant_Pool;
      Status : out Parse_Status)
   is
      Cursor    : Natural range 1 .. Max_Class_File_Size + 1 := 1;
      Pool_Slot : Natural range 1 .. Max_Constant_Pool_Count := 1;
      Tag       : Bytecode_VM.Byte;
      CP_Item   : Constant_Pool_Entry;
      Ref       : Natural;

      function Has_Bytes (At_Offset, Amount : Natural) return Boolean is
        (Amount = 0
           or else
             (At_Offset <= Length
                and then Amount <= Length - At_Offset + 1));

      function Read_U2 (At_Offset : Positive) return U2_Value is
        (U2_Value (Image (At_Offset)) * 256
           + U2_Value (Image (At_Offset + 1)));

      function Read_U4 (At_Offset : Positive) return Bytecode_VM.Java_Int is
        (Bytecode_VM.Java_Int (Image (At_Offset)) * 16#1000000#
           + Bytecode_VM.Java_Int (Image (At_Offset + 1)) * 16#10000#
           + Bytecode_VM.Java_Int (Image (At_Offset + 2)) * 16#100#
           + Bytecode_VM.Java_Int (Image (At_Offset + 3)));

      function Reference_Has_Kind
        (Index : Constant_Pool_Reference;
         Kind  : Constant_Kind) return Boolean
      is
        (Index > 0
           and then Index < Parsed.Count
           and then Parsed.Entries (Constant_Pool_Slot (Index)).Kind = Kind);
   begin
      Parsed := (others => <>);
      Status := Truncated_Input;

      if Length < 10 then
         return;
      end if;

      if Image (1) /= 16#CA#
        or else Image (2) /= 16#FE#
        or else Image (3) /= 16#BA#
        or else Image (4) /= 16#BE#
      then
         Status := Invalid_Magic;
         return;
      end if;

      Parsed.Minor_Version := Read_U2 (5);
      Parsed.Major_Version := Read_U2 (7);
      if Parsed.Major_Version < 45 then
         Status := Unsupported_Version;
         return;
      end if;

      Ref := Read_U2 (9);
      if Ref = 0 then
         Status := Invalid_Constant_Pool_Count;
         return;
      elsif Ref > Max_Constant_Pool_Count then
         Status := Unsupported_Constant_Pool_Size;
         return;
      end if;

      Parsed.Count := Constant_Pool_Count (Ref);
      Cursor := 11;
      Pool_Slot := 1;

      while Pool_Slot < Parsed.Count loop
         if not Has_Bytes (Cursor, 1) then
            Status := Truncated_Input;
            return;
         end if;

         Tag := Image (Cursor);
         Cursor := Cursor + 1;
         CP_Item := (others => <>);

         case Tag is
            when 1 =>
               if not Has_Bytes (Cursor, 2) then
                  Status := Truncated_Input;
                  return;
               end if;
               CP_Item.Kind := Utf8;
               CP_Item.Utf8_Length := Read_U2 (Cursor);
               Cursor := Cursor + 2;
               CP_Item.Utf8_Offset := Class_File_Offset (Cursor);
               if not Has_Bytes (Cursor, CP_Item.Utf8_Length) then
                  Status := Truncated_Input;
                  return;
               end if;
               Cursor := Cursor + CP_Item.Utf8_Length;

            when 3 | 4 =>
               if not Has_Bytes (Cursor, 4) then
                  Status := Truncated_Input;
                  return;
               end if;
               if Tag = 3 then
                  CP_Item.Kind := Integer_Constant;
               else
                  CP_Item.Kind := Float_Constant;
               end if;
               CP_Item.Low_Bits := Read_U4 (Cursor);
               Cursor := Cursor + 4;

            when 5 | 6 =>
               if not Has_Bytes (Cursor, 8) then
                  Status := Truncated_Input;
                  return;
               elsif Pool_Slot + 1 >= Parsed.Count then
                  Status := Invalid_Constant_Pool_Count;
                  return;
               end if;
               if Tag = 5 then
                  CP_Item.Kind := Long_Constant;
               else
                  CP_Item.Kind := Double_Constant;
               end if;
               CP_Item.High_Bits := Read_U4 (Cursor);
               CP_Item.Low_Bits := Read_U4 (Cursor + 4);
               Cursor := Cursor + 8;
               Parsed.Entries (Pool_Slot + 1).Kind := Reserved_Slot;

            when 7 | 8 =>
               if not Has_Bytes (Cursor, 2) then
                  Status := Truncated_Input;
                  return;
               end if;
               if Tag = 7 then
                  CP_Item.Kind := Class_Constant;
               else
                  CP_Item.Kind := String_Constant;
               end if;
               CP_Item.First_Ref := Read_U2 (Cursor);
               Cursor := Cursor + 2;

            when 9 | 10 | 11 | 12 =>
               if not Has_Bytes (Cursor, 4) then
                  Status := Truncated_Input;
                  return;
               end if;
               case Tag is
                  when 9 =>
                     CP_Item.Kind := Field_Reference;
                  when 10 =>
                     CP_Item.Kind := Method_Reference;
                  when 11 =>
                     CP_Item.Kind := Interface_Method_Reference;
                  when 12 =>
                     CP_Item.Kind := Name_And_Type;
                  when others =>
                     null;
               end case;
               CP_Item.First_Ref := Read_U2 (Cursor);
               CP_Item.Second_Ref := Read_U2 (Cursor + 2);
               Cursor := Cursor + 4;

            when others =>
               Status := Unsupported_Constant_Tag;
               return;
         end case;

         Parsed.Entries (Pool_Slot) := CP_Item;
         if Tag = 5 or else Tag = 6 then
            Pool_Slot := Pool_Slot + 2;
         else
            Pool_Slot := Pool_Slot + 1;
         end if;
      end loop;

      for I in 1 .. Parsed.Count - 1 loop
         case Parsed.Entries (I).Kind is
            when Class_Constant | String_Constant =>
               if not Reference_Has_Kind
                   (Parsed.Entries (I).First_Ref, Utf8)
               then
                  Status := Invalid_Constant_Reference;
                  return;
               end if;

            when Field_Reference | Method_Reference
               | Interface_Method_Reference =>
               if not Reference_Has_Kind
                   (Parsed.Entries (I).First_Ref, Class_Constant)
                 or else not Reference_Has_Kind
                   (Parsed.Entries (I).Second_Ref, Name_And_Type)
               then
                  Status := Invalid_Constant_Reference;
                  return;
               end if;

            when Name_And_Type =>
               if not Reference_Has_Kind
                   (Parsed.Entries (I).First_Ref, Utf8)
                 or else not Reference_Has_Kind
                   (Parsed.Entries (I).Second_Ref, Utf8)
               then
                  Status := Invalid_Constant_Reference;
                  return;
               end if;

            when others =>
               null;
         end case;
      end loop;

      Parsed.Next_Offset := Class_File_Offset (Cursor);
      Status := Success;
   end Parse_Constant_Pool;
end Class_File_Reader;
