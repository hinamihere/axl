with Ada.Containers.Vectors;
with Interfaces;
with Axl.Connection;
with Axl.Results;
with Axl.Types;
with Axl.Value_Lists;
with Axl.Wire;

package Axl.Requests is

   use Axl.Types;

   subtype Connection is Axl.Connection.Connection;

   type Window_Attribute is
     (Back_Pixmap, Back_Pixel, Border_Pixmap, Border_Pixel, Bit_Gravity, Win_Gravity,
      Backing_Store, Backing_Planes, Backing_Pixel, Override_Redirect, Save_Under,
      Event_Mask, Dont_Propagate, Colormap, Cursor);

   package Window_Attributes is new Value_Lists (Window_Attribute);

   type Config_Value is (X, Y, Width, Height, Border_Width, Sibling, Stack_Mode);

   package Config_Values is new Value_Lists (Config_Value);

   type GC_Value is
     (Function_Value, Plane_Mask, Foreground, Background, Line_Width, Line_Style, Cap_Style,
      Join_Style, Fill_Style, Fill_Rule, Tile, Stipple, Tile_Stipple_X, Tile_Stipple_Y, Font,
      Subwindow_Mode, Graphics_Exposures, Clip_X, Clip_Y, Clip_Mask, Dash_Offset, Dashes,
      Arc_Mode);

   package GC_Values is new Value_Lists (GC_Value);

   function Signed (V : Int16) return Card32;

   type Rect16_Array is array (Positive range <>) of Rect16;

   type Save_Set_Mode is (Insert, Delete);

   type Revert_To is (Revert_None, Revert_Pointer_Root, Revert_Parent);

   Current_Time : constant Timestamp := 0;
   Pointer_Root : constant Window_Id := 1;

   procedure Create_Window
     (C       : in out Connection;
      Id      : Window_Id;
      Parent  : Window_Id;
      Area    : Rect16;
      Border  : Card16 := 0;
      Class   : Window_Class := Input_Output;
      Depth   : Wire.U8 := 0;
      Visual  : Visual_Id := Copy_From_Parent_Visual;
      Attrs   : Window_Attributes.Value_List := Window_Attributes.Empty);

   procedure Change_Window_Attributes
     (C : in out Connection; W : Window_Id; Attrs : Window_Attributes.Value_List);

   procedure Destroy_Window (C : in out Connection; W : Window_Id);

   procedure Change_Save_Set (C : in out Connection; W : Window_Id; Mode : Save_Set_Mode);

   procedure Reparent_Window
     (C : in out Connection; W, Parent : Window_Id; X, Y : Int16);

   procedure Map_Window (C : in out Connection; W : Window_Id);

   procedure Unmap_Window (C : in out Connection; W : Window_Id);

   procedure Configure_Window
     (C : in out Connection; W : Window_Id; Values : Config_Values.Value_List);

   type Geometry_Info is record
      Root         : Window_Id := No_Window;
      Depth        : Wire.U8 := 0;
      Area         : Rect16;
      Border_Width : Card16 := 0;
   end record;

   package Geometry_Results is new Results (Geometry_Info);

   type Geometry_Cookie is record
      Seq : Axl.Connection.Sequence_Number := 0;
   end record;

   function Get_Geometry (C : in out Connection; D : XID) return Geometry_Cookie;

   function Reply (C : in out Connection; K : Geometry_Cookie) return Geometry_Results.Result;

   package Window_Vectors is new Ada.Containers.Vectors (Positive, Window_Id);

   type Tree_Info is record
      Root     : Window_Id := No_Window;
      Parent   : Window_Id := No_Window;
      Children : Window_Vectors.Vector;
   end record;

   package Tree_Results is new Results (Tree_Info);

   type Tree_Cookie is record
      Seq : Axl.Connection.Sequence_Number := 0;
   end record;

   function Query_Tree (C : in out Connection; W : Window_Id) return Tree_Cookie;

   function Reply (C : in out Connection; K : Tree_Cookie) return Tree_Results.Result;

   package Atom_Results is new Results (Atom);

   type Atom_Cookie is record
      Seq : Axl.Connection.Sequence_Number := 0;
   end record;

   function Intern_Atom
     (C : in out Connection; Name : String; Only_If_Exists : Boolean := False) return Atom_Cookie;

   function Reply (C : in out Connection; K : Atom_Cookie) return Atom_Results.Result;

   type Property_Format is range 0 .. 32
   with Static_Predicate => Property_Format in 0 | 8 | 16 | 32;

   procedure Change_Property
     (C        : in out Connection;
      W        : Window_Id;
      Property : Atom;
      Typ      : Atom;
      Format   : Property_Format;
      Data     : Wire.Byte_Array;
      Mode     : Prop_Mode := Replace)
   with Pre => Format /= 0 and then Data'Length mod (Natural (Format) / 8) = 0;

   procedure Change_Property_32
     (C        : in out Connection;
      W        : Window_Id;
      Property : Atom;
      Typ      : Atom;
      Values   : Card32_Array;
      Mode     : Prop_Mode := Replace);

   procedure Change_Property_String
     (C : in out Connection; W : Window_Id; Property, Typ : Atom; Value : String);

   procedure Delete_Property (C : in out Connection; W : Window_Id; Property : Atom);

   package Byte_Vectors is new Ada.Containers.Vectors (Positive, Wire.U8, Interfaces."=");

   type Property_Info is record
      Format      : Property_Format := 0;
      Typ         : Atom := No_Atom;
      Bytes_After : Card32 := 0;
      Value       : Byte_Vectors.Vector;
   end record;

   function Value_Bytes (P : Property_Info) return Wire.Byte_Array;

   function Value_32 (P : Property_Info; Index : Positive) return Card32
   with Pre => P.Format = 32 and then Index <= Natural (P.Value.Length) / 4;

   package Property_Results is new Results (Property_Info);

   type Property_Cookie is record
      Seq : Axl.Connection.Sequence_Number := 0;
   end record;

   function Get_Property
     (C        : in out Connection;
      W        : Window_Id;
      Property : Atom;
      Typ      : Atom := Any_Property_Type;
      Offset   : Card32 := 0;
      Length   : Card32 := 1024;
      Delete   : Boolean := False) return Property_Cookie;

   function Reply (C : in out Connection; K : Property_Cookie) return Property_Results.Result;

   procedure Send_Event
     (C           : in out Connection;
      Destination : Window_Id;
      Mask        : Types.Event_Mask;
      Event       : Axl.Connection.Message;
      Propagate   : Boolean := False);

   procedure Grab_Key
     (C         : in out Connection;
      Window    : Window_Id;
      Modifiers : Wire.U16;
      Key       : Keycode;
      Owner     : Boolean := True);

   procedure Ungrab_Key
     (C : in out Connection; Window : Window_Id; Modifiers : Wire.U16; Key : Keycode);

   procedure Set_Input_Focus
     (C : in out Connection; W : Window_Id; Revert : Revert_To := Revert_Pointer_Root;
      Time : Timestamp := Current_Time);

   procedure Grab_Server (C : in out Connection);

   procedure Ungrab_Server (C : in out Connection);

   procedure Open_Font (C : in out Connection; Id : Font_Id; Name : String);

   procedure Close_Font (C : in out Connection; Id : Font_Id);

   procedure Create_GC
     (C : in out Connection; Id : GContext_Id; Drawable : XID; Values : GC_Values.Value_List);

   procedure Change_GC (C : in out Connection; Id : GContext_Id; Values : GC_Values.Value_List);

   procedure Free_GC (C : in out Connection; Id : GContext_Id);

   procedure Clear_Area
     (C : in out Connection; W : Window_Id; Area : Rect16; Exposures : Boolean := False);

   procedure Poly_Fill_Rectangle
     (C : in out Connection; Drawable : XID; GC : GContext_Id; Rects : Rect16_Array);

   procedure Image_Text_8
     (C : in out Connection; Drawable : XID; GC : GContext_Id; X, Y : Int16; Text : String)
   with Pre => Text'Length <= 255;

   type Map_State is (Unmapped, Unviewable, Viewable);

   type Window_Attributes_Info is record
      Visual            : Visual_Id := 0;
      Class             : Window_Class := Input_Output;
      Map               : Map_State := Unmapped;
      Override_Redirect : Boolean := False;
      Colormap          : Colormap_Id := 0;
      All_Event_Masks   : Types.Event_Mask := 0;
      Your_Event_Mask   : Types.Event_Mask := 0;
   end record;

   package Window_Attributes_Results is new Results (Window_Attributes_Info);

   type Window_Attributes_Cookie is record
      Seq : Axl.Connection.Sequence_Number := 0;
   end record;

   function Get_Window_Attributes
     (C : in out Connection; W : Window_Id) return Window_Attributes_Cookie;

   function Reply
     (C : in out Connection; K : Window_Attributes_Cookie) return Window_Attributes_Results.Result;

   type Atom_Name_Cookie is record
      Seq : Axl.Connection.Sequence_Number := 0;
   end record;

   function Get_Atom_Name (C : in out Connection; A : Atom) return Atom_Name_Cookie;

   function Reply (C : in out Connection; K : Atom_Name_Cookie) return String;

   procedure Set_Selection_Owner
     (C : in out Connection; Owner : Window_Id; Selection : Atom;
      Time : Timestamp := Current_Time);

   package Window_Results is new Results (Window_Id);

   type Window_Cookie is record
      Seq : Axl.Connection.Sequence_Number := 0;
   end record;

   function Get_Selection_Owner (C : in out Connection; Selection : Atom) return Window_Cookie;

   function Reply (C : in out Connection; K : Window_Cookie) return Window_Results.Result;

   type Grab_Mode is (Sync, Async);

   type Grab_Status is (Success, Already_Grabbed, Invalid_Time, Not_Viewable, Frozen);

   package Grab_Results is new Results (Grab_Status);

   type Grab_Cookie is record
      Seq : Axl.Connection.Sequence_Number := 0;
   end record;

   function Grab_Pointer
     (C            : in out Connection;
      Window       : Window_Id;
      Mask         : Types.Event_Mask;
      Cursor       : Cursor_Id := No_Cursor;
      Confine_To   : Window_Id := No_Window;
      Owner_Events : Boolean := False;
      Pointer_Mode : Grab_Mode := Async;
      Time         : Timestamp := Current_Time) return Grab_Cookie;

   function Reply (C : in out Connection; K : Grab_Cookie) return Grab_Results.Result;

   procedure Ungrab_Pointer (C : in out Connection; Time : Timestamp := Current_Time);

   subtype Button is Wire.U8;

   Any_Button : constant Button := 0;

   procedure Grab_Button
     (C            : in out Connection;
      Window       : Window_Id;
      Which        : Button;
      Modifiers    : Wire.U16;
      Mask         : Types.Event_Mask;
      Pointer_Mode : Grab_Mode := Async;
      Owner_Events : Boolean := False;
      Cursor       : Cursor_Id := No_Cursor;
      Confine_To   : Window_Id := No_Window);

   procedure Ungrab_Button
     (C : in out Connection; Window : Window_Id; Which : Button; Modifiers : Wire.U16);

   type Allow_Mode is
     (Async_Pointer, Sync_Pointer, Replay_Pointer, Async_Keyboard, Sync_Keyboard,
      Replay_Keyboard, Async_Both, Sync_Both);

   procedure Allow_Events
     (C : in out Connection; Mode : Allow_Mode; Time : Timestamp := Current_Time);

   type Pointer_Info is record
      Same_Screen    : Boolean := False;
      Root           : Window_Id := No_Window;
      Child          : Window_Id := No_Window;
      Root_X, Root_Y : Int16 := 0;
      Win_X, Win_Y   : Int16 := 0;
      Mask           : Wire.U16 := 0;
   end record;

   package Pointer_Results is new Results (Pointer_Info);

   type Pointer_Cookie is record
      Seq : Axl.Connection.Sequence_Number := 0;
   end record;

   function Query_Pointer (C : in out Connection; W : Window_Id) return Pointer_Cookie;

   function Reply (C : in out Connection; K : Pointer_Cookie) return Pointer_Results.Result;

   procedure Warp_Pointer
     (C : in out Connection; Destination : Window_Id; X, Y : Int16;
      Source : Window_Id := No_Window; Source_Area : Rect16 := (0, 0, 0, 0));

   type Font_Info is record
      Ascent          : Int16 := 0;
      Descent         : Int16 := 0;
      Min_Char_Width  : Int16 := 0;
      Max_Char_Width  : Int16 := 0;
   end record;

   package Font_Results is new Results (Font_Info);

   type Font_Cookie is record
      Seq : Axl.Connection.Sequence_Number := 0;
   end record;

   function Query_Font (C : in out Connection; Font : Font_Id) return Font_Cookie;

   function Reply (C : in out Connection; K : Font_Cookie) return Font_Results.Result;

   type Text_Extents is record
      Font_Ascent     : Int16 := 0;
      Font_Descent    : Int16 := 0;
      Overall_Ascent  : Int16 := 0;
      Overall_Descent : Int16 := 0;
      Overall_Width   : Int32 := 0;
      Overall_Left    : Int32 := 0;
      Overall_Right   : Int32 := 0;
   end record;

   package Extents_Results is new Results (Text_Extents);

   type Extents_Cookie is record
      Seq : Axl.Connection.Sequence_Number := 0;
   end record;

   function Query_Text_Extents
     (C : in out Connection; Font : Font_Id; Text : String) return Extents_Cookie;

   function Reply (C : in out Connection; K : Extents_Cookie) return Extents_Results.Result;

   procedure Create_Pixmap
     (C : in out Connection; Id : Pixmap_Id; Drawable : XID; Width, Height : Card16;
      Depth : Wire.U8);

   procedure Free_Pixmap (C : in out Connection; Id : Pixmap_Id);

   procedure Copy_Area
     (C : in out Connection; Source, Destination : XID; GC : GContext_Id;
      Source_X, Source_Y, Dest_X, Dest_Y : Int16; Width, Height : Card16);

   procedure Image_Text_16
     (C : in out Connection; Drawable : XID; GC : GContext_Id; X, Y : Int16;
      Text : Wide_String)
   with Pre => Text'Length <= 255;

   type Color_Info is record
      Red, Green, Blue : Wire.U16 := 0;
      Pixel            : Card32 := 0;
   end record;

   package Color_Results is new Results (Color_Info);

   type Color_Cookie is record
      Seq : Axl.Connection.Sequence_Number := 0;
   end record;

   function Alloc_Color
     (C : in out Connection; Colormap : Colormap_Id; Red, Green, Blue : Wire.U16)
      return Color_Cookie;

   function Reply (C : in out Connection; K : Color_Cookie) return Color_Results.Result;

   procedure Create_Glyph_Cursor
     (C                : in out Connection;
      Id               : Cursor_Id;
      Font             : Font_Id;
      Glyph            : Wire.U16;
      Fore_R, Fore_G, Fore_B : Wire.U16 := 0;
      Back_R, Back_G, Back_B : Wire.U16 := 16#FFFF#);

   type Extension_Info is record
      Present     : Boolean := False;
      Major       : Wire.U8 := 0;
      First_Event : Wire.U8 := 0;
      First_Error : Wire.U8 := 0;
   end record;

   package Extension_Results is new Results (Extension_Info);

   type Extension_Cookie is record
      Seq : Axl.Connection.Sequence_Number := 0;
   end record;

   function Query_Extension (C : in out Connection; Name : String) return Extension_Cookie;

   function Reply (C : in out Connection; K : Extension_Cookie) return Extension_Results.Result;

   procedure Kill_Client (C : in out Connection; Resource : XID);

end Axl.Requests;
