with Interfaces;

package Axl.Wire with SPARK_Mode is

   Max_Buffer : constant := 65_536;

   subtype U8 is Interfaces.Unsigned_8;
   subtype U16 is Interfaces.Unsigned_16;
   subtype U32 is Interfaces.Unsigned_32;
   type I16 is range -32_768 .. 32_767;

   type Byte_Array is array (Positive range <>) of U8;

   subtype Buffer_Length is Natural range 0 .. Max_Buffer;

   type Buffer is record
      Data   : Byte_Array (1 .. Max_Buffer) := [others => 0];
      Length : Buffer_Length := 0;
   end record;

   function Pad_Size (Len : Natural) return Natural is ((4 - Len mod 4) mod 4);

   function Room (B : Buffer) return Buffer_Length is (Max_Buffer - B.Length);

   function Contents (B : Buffer) return Byte_Array is (B.Data (1 .. B.Length));

   procedure Clear (B : in out Buffer) with Post => B.Length = 0;

   procedure Put_U8 (B : in out Buffer; V : U8) with
     Pre  => Room (B) >= 1,
     Post => B.Length = B.Length'Old + 1;

   procedure Put_U16 (B : in out Buffer; V : U16) with
     Pre  => Room (B) >= 2,
     Post => B.Length = B.Length'Old + 2;

   procedure Put_U32 (B : in out Buffer; V : U32) with
     Pre  => Room (B) >= 4,
     Post => B.Length = B.Length'Old + 4;

   procedure Put_I16 (B : in out Buffer; V : I16) with
     Pre  => Room (B) >= 2,
     Post => B.Length = B.Length'Old + 2;

   procedure Put_Bytes (B : in out Buffer; V : Byte_Array) with
     Pre  => V'Length <= Room (B),
     Post => B.Length = B.Length'Old + V'Length;

   procedure Put_String (B : in out Buffer; V : String) with
     Pre  => V'Length <= Room (B),
     Post => B.Length = B.Length'Old + V'Length;

   procedure Pad (B : in out Buffer; N : Natural) with
     Pre  => N <= Room (B),
     Post => B.Length = B.Length'Old + N;

   procedure Pad_To_4 (B : in out Buffer) with
     Pre  => Room (B) >= 3,
     Post => B.Length mod 4 = 0 and then B.Length >= B.Length'Old;

   function Has (Data : Byte_Array; Pos : Positive; N : Positive) return Boolean is
     (Pos >= Data'First and then Pos <= Data'Last and then N - 1 <= Data'Last - Pos);

   function Get_U8 (Data : Byte_Array; Pos : Positive) return U8 is (Data (Pos))
   with Pre => Has (Data, Pos, 1);

   function Get_U16 (Data : Byte_Array; Pos : Positive) return U16
   with Pre => Has (Data, Pos, 2);

   function Get_U16_BE (Data : Byte_Array; Pos : Positive) return U16
   with Pre => Has (Data, Pos, 2);

   function Get_U32 (Data : Byte_Array; Pos : Positive) return U32
   with Pre => Has (Data, Pos, 4);

   function Get_I16 (Data : Byte_Array; Pos : Positive) return I16
   with Pre => Has (Data, Pos, 2);

   function To_Bytes (S : String) return Byte_Array
   with Post => To_Bytes'Result'Length = S'Length and then To_Bytes'Result'First = 1;

   function To_String (B : Byte_Array) return String
   with Post => To_String'Result'Length = B'Length and then To_String'Result'First = 1;

end Axl.Wire;
