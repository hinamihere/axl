with Interfaces;

package Axl.Types is

   type XID is new Interfaces.Unsigned_32;
   type Window_Id is new XID;
   type Pixmap_Id is new XID;
   type GContext_Id is new XID;
   type Font_Id is new XID;
   type Colormap_Id is new XID;
   type Visual_Id is new XID;

   type Atom is new Interfaces.Unsigned_32;
   type Keysym is new Interfaces.Unsigned_32;
   type Timestamp is new Interfaces.Unsigned_32;

   type Keycode is range 8 .. 255;

   type Int16 is range -32_768 .. 32_767;
   type Card16 is range 0 .. 65_535;
   type Card32 is new Interfaces.Unsigned_32;
   type Int32 is range -2_147_483_648 .. 2_147_483_647;

   No_Window   : constant Window_Id   := 0;
   No_Pixmap   : constant Pixmap_Id   := 0;
   No_GContext : constant GContext_Id := 0;
   No_Font     : constant Font_Id     := 0;
   No_Atom     : constant Atom        := 0;
   No_Time     : constant Timestamp   := 0;

   type Stack_Mode_Kind is (Above, Below, Top_If, Bottom_If, Opposite);

end Axl.Types;
