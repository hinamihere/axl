package body Axl.Errors is

   use type Wire.U8;

   function Error_Name (Code : Wire.U8) return String is
     (case Code is
         when 1  => "BadRequest",
         when 2  => "BadValue",
         when 3  => "BadWindow",
         when 4  => "BadPixmap",
         when 5  => "BadAtom",
         when 6  => "BadCursor",
         when 7  => "BadFont",
         when 8  => "BadMatch",
         when 9  => "BadDrawable",
         when 10 => "BadAccess",
         when 11 => "BadAlloc",
         when 12 => "BadColormap",
         when 13 => "BadGC",
         when 14 => "BadIDChoice",
         when 15 => "BadName",
         when 16 => "BadLength",
         when 17 => "BadImplementation",
         when others => "Error" & Code'Image);

   function Request_Name (Opcode : Wire.U8) return String is
     (case Opcode is
         when 1   => "CreateWindow",
         when 2   => "ChangeWindowAttributes",
         when 3   => "GetWindowAttributes",
         when 4   => "DestroyWindow",
         when 6   => "ChangeSaveSet",
         when 7   => "ReparentWindow",
         when 8   => "MapWindow",
         when 10  => "UnmapWindow",
         when 12  => "ConfigureWindow",
         when 14  => "GetGeometry",
         when 15  => "QueryTree",
         when 16  => "InternAtom",
         when 17  => "GetAtomName",
         when 18  => "ChangeProperty",
         when 19  => "DeleteProperty",
         when 20  => "GetProperty",
         when 22  => "SetSelectionOwner",
         when 23  => "GetSelectionOwner",
         when 25  => "SendEvent",
         when 26  => "GrabPointer",
         when 27  => "UngrabPointer",
         when 28  => "GrabButton",
         when 29  => "UngrabButton",
         when 33  => "GrabKey",
         when 34  => "UngrabKey",
         when 35  => "AllowEvents",
         when 36  => "GrabServer",
         when 37  => "UngrabServer",
         when 38  => "QueryPointer",
         when 41  => "WarpPointer",
         when 42  => "SetInputFocus",
         when 43  => "GetInputFocus",
         when 45  => "OpenFont",
         when 46  => "CloseFont",
         when 47  => "QueryFont",
         when 48  => "QueryTextExtents",
         when 53  => "CreatePixmap",
         when 54  => "FreePixmap",
         when 55  => "CreateGC",
         when 56  => "ChangeGC",
         when 60  => "FreeGC",
         when 61  => "ClearArea",
         when 62  => "CopyArea",
         when 70  => "PolyFillRectangle",
         when 76  => "ImageText8",
         when 77  => "ImageText16",
         when 84  => "AllocColor",
         when 94  => "CreateGlyphCursor",
         when 98  => "QueryExtension",
         when 101 => "GetKeyboardMapping",
         when 113 => "KillClient",
         when 119 => "GetModifierMapping",
         when others => "Request" & Opcode'Image);

   Hex_Digits : constant String := "0123456789abcdef";

   function Hex (V : Wire.U32) return String is
      use type Wire.U32;
      R : String (1 .. 8);
      X : Wire.U32 := V;
   begin
      for I in reverse R'Range loop
         R (I) := Hex_Digits (Natural (X mod 16) + 1);
         X := X / 16;
      end loop;
      for I in R'Range loop
         if R (I) /= '0' or else I = R'Last then
            return "0x" & R (I .. R'Last);
         end if;
      end loop;
      return "0x0";
   end Hex;

   function Describe (C : Axl.Connection.Connection; E : Axl.Connection.Error_Info) return String is
      Opcode : constant Wire.U8 := C.Request_Opcode (E.Sequence);
      Major  : constant Wire.U8 := (if Opcode /= 0 then Opcode else E.Major);
   begin
      return Error_Name (E.Code) & " in " & Request_Name (Major)
        & "(" & Hex (Wire.U32 (E.Bad_Value)) & ")";
   end Describe;

end Axl.Errors;
