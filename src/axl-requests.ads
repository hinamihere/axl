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

   procedure Kill_Client (C : in out Connection; Resource : XID);

end Axl.Requests;
