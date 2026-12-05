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

   type Card32_Array is array (Positive range <>) of Card32;

   No_Window   : constant Window_Id   := 0;
   No_Pixmap   : constant Pixmap_Id   := 0;
   No_GContext : constant GContext_Id := 0;
   No_Font     : constant Font_Id     := 0;
   No_Atom     : constant Atom        := 0;
   No_Time     : constant Timestamp   := 0;

   type Cursor_Id is new XID;

   No_Cursor : constant Cursor_Id := 0;

   type Stack_Mode_Kind is (Above, Below, Top_If, Bottom_If, Opposite);

   type Rect16 is record
      X, Y          : Int16 := 0;
      Width, Height : Card16 := 0;
   end record;

   type Event_Mask is new Interfaces.Unsigned_32;

   Key_Press_Mask             : constant Event_Mask := 2**0;
   Key_Release_Mask           : constant Event_Mask := 2**1;
   Button_Press_Mask          : constant Event_Mask := 2**2;
   Button_Release_Mask        : constant Event_Mask := 2**3;
   Enter_Window_Mask          : constant Event_Mask := 2**4;
   Leave_Window_Mask          : constant Event_Mask := 2**5;
   Pointer_Motion_Mask        : constant Event_Mask := 2**6;
   Button_Motion_Mask         : constant Event_Mask := 2**13;
   Exposure_Mask              : constant Event_Mask := 2**15;
   Structure_Notify_Mask      : constant Event_Mask := 2**17;
   Substructure_Notify_Mask   : constant Event_Mask := 2**19;
   Substructure_Redirect_Mask : constant Event_Mask := 2**20;
   Focus_Change_Mask          : constant Event_Mask := 2**21;
   Property_Change_Mask       : constant Event_Mask := 2**22;

   type Window_Class is (Copy_From_Parent, Input_Output, Input_Only);

   Copy_From_Parent_Visual : constant Visual_Id := 0;

   type Prop_Mode is (Replace, Prepend, Append);

   Any_Property_Type : constant Atom := 0;

   Atom_Atom     : constant Atom := 4;
   Atom_Cardinal : constant Atom := 6;
   Atom_String   : constant Atom := 31;
   Atom_Window   : constant Atom := 33;
   Atom_WM_Name  : constant Atom := 39;
   Atom_WM_Class : constant Atom := 67;

end Axl.Types;
