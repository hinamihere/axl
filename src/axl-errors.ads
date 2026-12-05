with Axl.Connection;
with Axl.Wire;

package Axl.Errors is

   Bad_Request   : constant Wire.U8 := 1;
   Bad_Value     : constant Wire.U8 := 2;
   Bad_Window    : constant Wire.U8 := 3;
   Bad_Pixmap    : constant Wire.U8 := 4;
   Bad_Atom      : constant Wire.U8 := 5;
   Bad_Cursor    : constant Wire.U8 := 6;
   Bad_Font      : constant Wire.U8 := 7;
   Bad_Match     : constant Wire.U8 := 8;
   Bad_Drawable  : constant Wire.U8 := 9;
   Bad_Access    : constant Wire.U8 := 10;
   Bad_Alloc     : constant Wire.U8 := 11;
   Bad_Colormap  : constant Wire.U8 := 12;
   Bad_GC        : constant Wire.U8 := 13;
   Bad_ID_Choice : constant Wire.U8 := 14;
   Bad_Name      : constant Wire.U8 := 15;
   Bad_Length    : constant Wire.U8 := 16;
   Bad_Implementation : constant Wire.U8 := 17;

   function Error_Name (Code : Wire.U8) return String;

   function Request_Name (Opcode : Wire.U8) return String;

   function Describe (C : Axl.Connection.Connection; E : Axl.Connection.Error_Info) return String;

end Axl.Errors;
