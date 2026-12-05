package body Axl.Wire with SPARK_Mode is

   use type Interfaces.Unsigned_16;
   use type Interfaces.Unsigned_32;

   procedure Put_U8 (B : in out Buffer; V : Interfaces.Unsigned_8) is
   begin
      B.Data (B.Length + 1) := V;
      B.Length := B.Length + 1;
   end Put_U8;

   procedure Put_U16 (B : in out Buffer; V : Interfaces.Unsigned_16) is
   begin
      B.Data (B.Length + 1) := Interfaces.Unsigned_8 (V and 16#00FF#);
      B.Data (B.Length + 2) :=
        Interfaces.Unsigned_8 (Interfaces.Shift_Right (V, 8));
      B.Length := B.Length + 2;
   end Put_U16;

   procedure Put_U32 (B : in out Buffer; V : Interfaces.Unsigned_32) is
   begin
      B.Data (B.Length + 1) := Interfaces.Unsigned_8 (V and 16#0000_00FF#);
      B.Data (B.Length + 2) :=
        Interfaces.Unsigned_8 (Interfaces.Shift_Right (V, 8) and 16#FF#);
      B.Data (B.Length + 3) :=
        Interfaces.Unsigned_8 (Interfaces.Shift_Right (V, 16) and 16#FF#);
      B.Data (B.Length + 4) :=
        Interfaces.Unsigned_8 (Interfaces.Shift_Right (V, 24));
      B.Length := B.Length + 4;
   end Put_U32;

   procedure Put_Bytes (B : in out Buffer; V : Byte_Array) is
   begin
      for I in V'Range loop
         B.Data (B.Length + 1 + (I - V'First)) := V (I);
      end loop;
      B.Length := B.Length + V'Length;
   end Put_Bytes;

   procedure Put_Padded (B : in out Buffer; V : String) is
      Len : constant Natural := V'Length;
   begin
      for I in V'Range loop
         B.Data (B.Length + 1 + (I - V'First)) :=
           Interfaces.Unsigned_8 (Character'Pos (V (I)));
      end loop;
      B.Length := B.Length + Len;
      Pad (B, Pad_Size (Len));
   end Put_Padded;

   procedure Pad (B : in out Buffer; N : Natural) is
   begin
      for I in 1 .. N loop
         B.Data (B.Length + I) := 0;
      end loop;
      B.Length := B.Length + N;
   end Pad;

   function Get_U16 (Data : Byte_Array; Pos : Positive)
     return Interfaces.Unsigned_16 is
     (Interfaces.Unsigned_16 (Data (Pos))
      or Interfaces.Shift_Left (Interfaces.Unsigned_16 (Data (Pos + 1)), 8));

   function Get_U32 (Data : Byte_Array; Pos : Positive)
     return Interfaces.Unsigned_32 is
     (Interfaces.Unsigned_32 (Data (Pos))
      or Interfaces.Shift_Left (Interfaces.Unsigned_32 (Data (Pos + 1)), 8)
      or Interfaces.Shift_Left (Interfaces.Unsigned_32 (Data (Pos + 2)), 16)
      or Interfaces.Shift_Left (Interfaces.Unsigned_32 (Data (Pos + 3)), 24));

end Axl.Wire;
