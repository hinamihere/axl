package body Axl.Wire with SPARK_Mode is

   use type Interfaces.Unsigned_16;
   use type Interfaces.Unsigned_32;

   procedure Clear (B : in out Buffer) is
   begin
      B.Length := 0;
   end Clear;

   procedure Put_U8 (B : in out Buffer; V : U8) is
   begin
      B.Data (B.Length + 1) := V;
      B.Length := B.Length + 1;
   end Put_U8;

   procedure Put_U16 (B : in out Buffer; V : U16) is
   begin
      B.Data (B.Length + 1) := U8 (V and 16#FF#);
      B.Data (B.Length + 2) := U8 (Interfaces.Shift_Right (V, 8));
      B.Length := B.Length + 2;
   end Put_U16;

   procedure Put_U32 (B : in out Buffer; V : U32) is
   begin
      B.Data (B.Length + 1) := U8 (V and 16#FF#);
      B.Data (B.Length + 2) := U8 (Interfaces.Shift_Right (V, 8) and 16#FF#);
      B.Data (B.Length + 3) := U8 (Interfaces.Shift_Right (V, 16) and 16#FF#);
      B.Data (B.Length + 4) := U8 (Interfaces.Shift_Right (V, 24));
      B.Length := B.Length + 4;
   end Put_U32;

   procedure Put_I16 (B : in out Buffer; V : I16) is
   begin
      if V < 0 then
         Put_U16 (B, U16 (Integer (V) + 65_536));
      else
         Put_U16 (B, U16 (V));
      end if;
   end Put_I16;

   procedure Put_Bytes (B : in out Buffer; V : Byte_Array) is
      Start : constant Buffer_Length := B.Length;
   begin
      for I in V'Range loop
         pragma Loop_Invariant (B.Length = Start);
         B.Data (Start + 1 + (I - V'First)) := V (I);
      end loop;
      B.Length := Start + V'Length;
   end Put_Bytes;

   procedure Put_String (B : in out Buffer; V : String) is
   begin
      Put_Bytes (B, To_Bytes (V));
   end Put_String;

   procedure Pad (B : in out Buffer; N : Natural) is
      Start : constant Buffer_Length := B.Length;
   begin
      for I in 1 .. N loop
         pragma Loop_Invariant (B.Length = Start);
         B.Data (Start + I) := 0;
      end loop;
      B.Length := Start + N;
   end Pad;

   procedure Pad_To_4 (B : in out Buffer) is
   begin
      Pad (B, Pad_Size (B.Length));
   end Pad_To_4;

   function Get_U16 (Data : Byte_Array; Pos : Positive) return U16 is
     (U16 (Data (Pos)) or Interfaces.Shift_Left (U16 (Data (Pos + 1)), 8));

   function Get_U16_BE (Data : Byte_Array; Pos : Positive) return U16 is
     (Interfaces.Shift_Left (U16 (Data (Pos)), 8) or U16 (Data (Pos + 1)));

   function Get_U32 (Data : Byte_Array; Pos : Positive) return U32 is
     (U32 (Data (Pos))
      or Interfaces.Shift_Left (U32 (Data (Pos + 1)), 8)
      or Interfaces.Shift_Left (U32 (Data (Pos + 2)), 16)
      or Interfaces.Shift_Left (U32 (Data (Pos + 3)), 24));

   function Get_I16 (Data : Byte_Array; Pos : Positive) return I16 is
      V : constant U16 := Get_U16 (Data, Pos);
   begin
      if V >= 32_768 then
         return I16 (Integer (V) - 65_536);
      else
         return I16 (V);
      end if;
   end Get_I16;

   function To_Bytes (S : String) return Byte_Array is
      R : Byte_Array (1 .. S'Length) := [others => 0];
   begin
      for I in R'Range loop
         R (I) := Character'Pos (S (S'First + (I - 1)));
      end loop;
      return R;
   end To_Bytes;

   function To_String (B : Byte_Array) return String is
      R : String (1 .. B'Length) := [others => ' '];
   begin
      for I in R'Range loop
         R (I) := Character'Val (B (B'First + (I - 1)));
      end loop;
      return R;
   end To_String;

end Axl.Wire;
