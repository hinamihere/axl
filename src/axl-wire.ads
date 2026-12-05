with Interfaces;

package Axl.Wire with SPARK_Mode is

   Max_Request_Length : constant := 16_777_215;
   Max_Buffer         : constant := 65_536;

   type Byte_Array is array (Positive range <>) of Interfaces.Unsigned_8;

   type Buffer is record
      Data   : Byte_Array (1 .. Max_Buffer);
      Length : Natural := 0;
   end record;

   function Pad_Size (Len : Natural) return Natural is
     ((4 - Len mod 4) mod 4);

   procedure Put_U8 (B : in out Buffer; V : Interfaces.Unsigned_8) with
     Pre => B.Length + 1 <= Max_Buffer;

   procedure Put_U16 (B : in out Buffer; V : Interfaces.Unsigned_16) with
     Pre => B.Length + 2 <= Max_Buffer;

   procedure Put_U32 (B : in out Buffer; V : Interfaces.Unsigned_32) with
     Pre => B.Length + 4 <= Max_Buffer;

   procedure Put_Bytes (B : in out Buffer; V : Byte_Array) with
     Pre => B.Length + V'Length <= Max_Buffer;

   procedure Put_Padded (B : in out Buffer; V : String) with
     Pre => B.Length + V'Length + Pad_Size (V'Length) <= Max_Buffer;

   procedure Pad (B : in out Buffer; N : Natural) with
     Pre => B.Length + N <= Max_Buffer;

   function Get_U16 (Data : Byte_Array; Pos : Positive)
     return Interfaces.Unsigned_16
   with Pre => Pos + 1 <= Data'Last;

   function Get_U32 (Data : Byte_Array; Pos : Positive)
     return Interfaces.Unsigned_32
   with Pre => Pos + 3 <= Data'Last;

end Axl.Wire;
