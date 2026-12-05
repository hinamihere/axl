package body Axl.Requests is

   use type Wire.U8;
   use type Wire.U16;
   use type Wire.U32;

   subtype Sequence_Number is Axl.Connection.Sequence_Number;

   function Signed (V : Int16) return Card32 is
     (if V < 0 then Card32 (Integer (V) + 2**16) or 16#FFFF_0000# else Card32 (V));

   procedure Start (B : in out Wire.Buffer; Opcode : Wire.U8; Data : Wire.U8 := 0) is
   begin
      Wire.Put_U8 (B, Opcode);
      Wire.Put_U8 (B, Data);
      Wire.Put_U16 (B, 0);
   end Start;

   function Finish
     (C : in out Connection; B : in out Wire.Buffer; Has_Reply : Boolean)
      return Sequence_Number
   is
   begin
      Wire.Pad_To_4 (B);
      B.Data (3) := Wire.U8 ((B.Length / 4) mod 256);
      B.Data (4) := Wire.U8 ((B.Length / 4) / 256);
      return C.Send (Wire.Contents (B), Has_Reply);
   end Finish;

   procedure Finish (C : in out Connection; B : in out Wire.Buffer) is
      Seq : constant Sequence_Number := Finish (C, B, Has_Reply => False);
      pragma Unreferenced (Seq);
   begin
      null;
   end Finish;

   procedure Simple (C : in out Connection; Opcode : Wire.U8; Id : XID; Data : Wire.U8 := 0) is
      B : Wire.Buffer;
   begin
      Start (B, Opcode, Data);
      Wire.Put_U32 (B, Wire.U32 (Id));
      Finish (C, B);
   end Simple;

   procedure Put_Rect (B : in out Wire.Buffer; R : Rect16) is
   begin
      Wire.Put_I16 (B, Wire.I16 (R.X));
      Wire.Put_I16 (B, Wire.I16 (R.Y));
      Wire.Put_U16 (B, Wire.U16 (R.Width));
      Wire.Put_U16 (B, Wire.U16 (R.Height));
   end Put_Rect;

   function Rect_At (D : Wire.Byte_Array; Pos : Positive) return Rect16 is
     ((Int16 (Wire.Get_I16 (D, Pos)), Int16 (Wire.Get_I16 (D, Pos + 2)),
       Card16 (Wire.Get_U16 (D, Pos + 4)), Card16 (Wire.Get_U16 (D, Pos + 6))));

   generic
      with package Res is new Results (<>);
      with function Decode (D : Wire.Byte_Array) return Res.Value_Type;
   function Generic_Reply (C : in out Connection; Seq : Sequence_Number) return Res.Result;

   function Generic_Reply (C : in out Connection; Seq : Sequence_Number) return Res.Result is
      R : constant Axl.Connection.Reply_Result := C.Wait_Reply (Seq);
   begin
      if not R.Ok then
         return (Ok => False, Error => R.Error);
      end if;
      return (Ok => True, Value => Decode (R.Data));
   exception
      when Constraint_Error =>
         raise Protocol_Error with "malformed reply";
   end Generic_Reply;

   function Win_At (D : Wire.Byte_Array; Pos : Positive) return Window_Id is
     (Window_Id (Wire.Get_U32 (D, Pos)));

   function I16_At (D : Wire.Byte_Array; Pos : Positive) return Int16 is
     (Int16 (Wire.Get_I16 (D, Pos)));

   function I32_At (D : Wire.Byte_Array; Pos : Positive) return Int32 is
     (Int32 (Long_Long_Integer (Wire.Get_U32 (D, Pos))
             - (if Wire.Get_U32 (D, Pos) >= 2**31 then 2**32 else 0)));

   procedure Create_Window
     (C       : in out Connection;
      Id      : Window_Id;
      Parent  : Window_Id;
      Area    : Rect16;
      Border  : Card16 := 0;
      Class   : Window_Class := Input_Output;
      Depth   : Wire.U8 := 0;
      Visual  : Visual_Id := Copy_From_Parent_Visual;
      Attrs   : Window_Attributes.Value_List := Window_Attributes.Empty)
   is
      B : Wire.Buffer;
   begin
      Start (B, 1, Depth);
      Wire.Put_U32 (B, Wire.U32 (Id));
      Wire.Put_U32 (B, Wire.U32 (Parent));
      Put_Rect (B, Area);
      Wire.Put_U16 (B, Wire.U16 (Border));
      Wire.Put_U16 (B, Window_Class'Pos (Class));
      Wire.Put_U32 (B, Wire.U32 (Visual));
      Wire.Put_U32 (B, Window_Attributes.Mask (Attrs));
      Window_Attributes.Put_Values (B, Attrs);
      Finish (C, B);
   end Create_Window;

   procedure Change_Window_Attributes
     (C : in out Connection; W : Window_Id; Attrs : Window_Attributes.Value_List)
   is
      B : Wire.Buffer;
   begin
      Start (B, 2);
      Wire.Put_U32 (B, Wire.U32 (W));
      Wire.Put_U32 (B, Window_Attributes.Mask (Attrs));
      Window_Attributes.Put_Values (B, Attrs);
      Finish (C, B);
   end Change_Window_Attributes;

   procedure Destroy_Window (C : in out Connection; W : Window_Id) is
   begin
      Simple (C, 4, XID (W));
   end Destroy_Window;

   procedure Change_Save_Set (C : in out Connection; W : Window_Id; Mode : Save_Set_Mode) is
   begin
      Simple (C, 6, XID (W), Save_Set_Mode'Pos (Mode));
   end Change_Save_Set;

   procedure Reparent_Window (C : in out Connection; W, Parent : Window_Id; X, Y : Int16) is
      B : Wire.Buffer;
   begin
      Start (B, 7);
      Wire.Put_U32 (B, Wire.U32 (W));
      Wire.Put_U32 (B, Wire.U32 (Parent));
      Wire.Put_I16 (B, Wire.I16 (X));
      Wire.Put_I16 (B, Wire.I16 (Y));
      Finish (C, B);
   end Reparent_Window;

   procedure Map_Window (C : in out Connection; W : Window_Id) is
   begin
      Simple (C, 8, XID (W));
   end Map_Window;

   procedure Unmap_Window (C : in out Connection; W : Window_Id) is
   begin
      Simple (C, 10, XID (W));
   end Unmap_Window;

   procedure Configure_Window
     (C : in out Connection; W : Window_Id; Values : Config_Values.Value_List)
   is
      B : Wire.Buffer;
   begin
      Start (B, 12);
      Wire.Put_U32 (B, Wire.U32 (W));
      Wire.Put_U16 (B, Wire.U16 (Config_Values.Mask (Values)));
      Wire.Put_U16 (B, 0);
      Config_Values.Put_Values (B, Values);
      Finish (C, B);
   end Configure_Window;

   function Get_Geometry (C : in out Connection; D : XID) return Geometry_Cookie is
      B : Wire.Buffer;
   begin
      Start (B, 14);
      Wire.Put_U32 (B, Wire.U32 (D));
      return (Seq => Finish (C, B, Has_Reply => True));
   end Get_Geometry;

   function Decode_Geometry (D : Wire.Byte_Array) return Geometry_Info is
     ((Root         => Win_At (D, 9),
       Depth        => D (D'First + 1),
       Area         => Rect_At (D, 13),
       Border_Width => Card16 (Wire.Get_U16 (D, 21))));

   function Geometry_Reply is new Generic_Reply (Geometry_Results, Decode_Geometry);

   function Reply (C : in out Connection; K : Geometry_Cookie) return Geometry_Results.Result is
     (Geometry_Reply (C, K.Seq));

   function Query_Tree (C : in out Connection; W : Window_Id) return Tree_Cookie is
      B : Wire.Buffer;
   begin
      Start (B, 15);
      Wire.Put_U32 (B, Wire.U32 (W));
      return (Seq => Finish (C, B, Has_Reply => True));
   end Query_Tree;

   function Decode_Tree (D : Wire.Byte_Array) return Tree_Info is
      T : Tree_Info;
   begin
      T.Root := Win_At (D, 9);
      T.Parent := Win_At (D, 13);
      for I in 1 .. Natural (Wire.Get_U16 (D, 17)) loop
         T.Children.Append (Win_At (D, 33 + 4 * (I - 1)));
      end loop;
      return T;
   end Decode_Tree;

   function Tree_Reply is new Generic_Reply (Tree_Results, Decode_Tree);

   function Reply (C : in out Connection; K : Tree_Cookie) return Tree_Results.Result is
     (Tree_Reply (C, K.Seq));

   function Intern_Atom
     (C : in out Connection; Name : String; Only_If_Exists : Boolean := False) return Atom_Cookie
   is
      B : Wire.Buffer;
   begin
      Start (B, 16, Boolean'Pos (Only_If_Exists));
      Wire.Put_U16 (B, Name'Length);
      Wire.Put_U16 (B, 0);
      Wire.Put_String (B, Name);
      return (Seq => Finish (C, B, Has_Reply => True));
   end Intern_Atom;

   function Decode_Atom (D : Wire.Byte_Array) return Atom is (Atom (Wire.Get_U32 (D, 9)));

   function Atom_Reply is new Generic_Reply (Atom_Results, Decode_Atom);

   function Reply (C : in out Connection; K : Atom_Cookie) return Atom_Results.Result is
     (Atom_Reply (C, K.Seq));

   procedure Change_Property
     (C        : in out Connection;
      W        : Window_Id;
      Property : Atom;
      Typ      : Atom;
      Format   : Property_Format;
      Data     : Wire.Byte_Array;
      Mode     : Prop_Mode := Replace)
   is
      B : Wire.Buffer;
   begin
      Start (B, 18, Prop_Mode'Pos (Mode));
      Wire.Put_U32 (B, Wire.U32 (W));
      Wire.Put_U32 (B, Wire.U32 (Property));
      Wire.Put_U32 (B, Wire.U32 (Typ));
      Wire.Put_U8 (B, Wire.U8 (Format));
      Wire.Pad (B, 3);
      Wire.Put_U32 (B, Wire.U32 (Data'Length / (Natural (Format) / 8)));
      Wire.Put_Bytes (B, Data);
      Finish (C, B);
   end Change_Property;

   procedure Change_Property_32
     (C        : in out Connection;
      W        : Window_Id;
      Property : Atom;
      Typ      : Atom;
      Values   : Card32_Array;
      Mode     : Prop_Mode := Replace)
   is
      B : Wire.Buffer;
   begin
      for V of Values loop
         Wire.Put_U32 (B, Wire.U32 (V));
      end loop;
      Change_Property (C, W, Property, Typ, 32, Wire.Contents (B), Mode);
   end Change_Property_32;

   procedure Change_Property_String
     (C : in out Connection; W : Window_Id; Property, Typ : Atom; Value : String) is
   begin
      Change_Property (C, W, Property, Typ, 8, Wire.To_Bytes (Value));
   end Change_Property_String;

   procedure Delete_Property (C : in out Connection; W : Window_Id; Property : Atom) is
      B : Wire.Buffer;
   begin
      Start (B, 19);
      Wire.Put_U32 (B, Wire.U32 (W));
      Wire.Put_U32 (B, Wire.U32 (Property));
      Finish (C, B);
   end Delete_Property;

   function Value_Bytes (P : Property_Info) return Wire.Byte_Array is
      R : Wire.Byte_Array (1 .. Natural (P.Value.Length));
   begin
      for I in R'Range loop
         R (I) := P.Value (I);
      end loop;
      return R;
   end Value_Bytes;

   function Value_32 (P : Property_Info; Index : Positive) return Card32 is
     (Card32 (Wire.Get_U32 (Value_Bytes (P), 4 * Index - 3)));

   function Get_Property
     (C        : in out Connection;
      W        : Window_Id;
      Property : Atom;
      Typ      : Atom := Any_Property_Type;
      Offset   : Card32 := 0;
      Length   : Card32 := 1024;
      Delete   : Boolean := False) return Property_Cookie
   is
      B : Wire.Buffer;
   begin
      Start (B, 20, Boolean'Pos (Delete));
      Wire.Put_U32 (B, Wire.U32 (W));
      Wire.Put_U32 (B, Wire.U32 (Property));
      Wire.Put_U32 (B, Wire.U32 (Typ));
      Wire.Put_U32 (B, Wire.U32 (Offset));
      Wire.Put_U32 (B, Wire.U32 (Length));
      return (Seq => Finish (C, B, Has_Reply => True));
   end Get_Property;

   function Decode_Property (D : Wire.Byte_Array) return Property_Info is
      P : Property_Info;
   begin
      if D (2) not in 0 | 8 | 16 | 32 then
         raise Protocol_Error with "bad property format";
      end if;
      P.Format := Property_Format (D (2));
      P.Typ := Atom (Wire.Get_U32 (D, 9));
      P.Bytes_After := Card32 (Wire.Get_U32 (D, 13));
      declare
         Bytes : constant Natural := Natural (Wire.Get_U32 (D, 17)) * Natural (P.Format) / 8;
      begin
         if 32 + Bytes > D'Length then
            raise Protocol_Error with "truncated property reply";
         end if;
         for I in 1 .. Bytes loop
            P.Value.Append (D (32 + I));
         end loop;
      end;
      return P;
   end Decode_Property;

   function Property_Reply is new Generic_Reply (Property_Results, Decode_Property);

   function Reply (C : in out Connection; K : Property_Cookie) return Property_Results.Result is
     (Property_Reply (C, K.Seq));

   procedure Send_Event
     (C           : in out Connection;
      Destination : Window_Id;
      Mask        : Types.Event_Mask;
      Event       : Axl.Connection.Message;
      Propagate   : Boolean := False)
   is
      B : Wire.Buffer;
   begin
      Start (B, 25, Boolean'Pos (Propagate));
      Wire.Put_U32 (B, Wire.U32 (Destination));
      Wire.Put_U32 (B, Wire.U32 (Mask));
      Wire.Put_Bytes (B, Event);
      Finish (C, B);
   end Send_Event;

   procedure Grab_Key
     (C         : in out Connection;
      Window    : Window_Id;
      Modifiers : Wire.U16;
      Key       : Keycode;
      Owner     : Boolean := True)
   is
      Async : constant := 1;
      B     : Wire.Buffer;
   begin
      Start (B, 33, Boolean'Pos (Owner));
      Wire.Put_U32 (B, Wire.U32 (Window));
      Wire.Put_U16 (B, Modifiers);
      Wire.Put_U8 (B, Wire.U8 (Key));
      Wire.Put_U8 (B, Async);
      Wire.Put_U8 (B, Async);
      Wire.Pad (B, 3);
      Finish (C, B);
   end Grab_Key;

   procedure Ungrab_Key
     (C : in out Connection; Window : Window_Id; Modifiers : Wire.U16; Key : Keycode)
   is
      B : Wire.Buffer;
   begin
      Start (B, 34, Wire.U8 (Key));
      Wire.Put_U32 (B, Wire.U32 (Window));
      Wire.Put_U16 (B, Modifiers);
      Wire.Pad (B, 2);
      Finish (C, B);
   end Ungrab_Key;

   procedure Set_Input_Focus
     (C : in out Connection; W : Window_Id; Revert : Revert_To := Revert_Pointer_Root;
      Time : Timestamp := Current_Time)
   is
      B : Wire.Buffer;
   begin
      Start (B, 42, Revert_To'Pos (Revert));
      Wire.Put_U32 (B, Wire.U32 (W));
      Wire.Put_U32 (B, Wire.U32 (Time));
      Finish (C, B);
   end Set_Input_Focus;

   procedure Grab_Server (C : in out Connection) is
      B : Wire.Buffer;
   begin
      Start (B, 36);
      Finish (C, B);
   end Grab_Server;

   procedure Ungrab_Server (C : in out Connection) is
      B : Wire.Buffer;
   begin
      Start (B, 37);
      Finish (C, B);
   end Ungrab_Server;

   procedure Open_Font (C : in out Connection; Id : Font_Id; Name : String) is
      B : Wire.Buffer;
   begin
      Start (B, 45);
      Wire.Put_U32 (B, Wire.U32 (Id));
      Wire.Put_U16 (B, Name'Length);
      Wire.Put_U16 (B, 0);
      Wire.Put_String (B, Name);
      Finish (C, B);
   end Open_Font;

   procedure Close_Font (C : in out Connection; Id : Font_Id) is
   begin
      Simple (C, 46, XID (Id));
   end Close_Font;

   procedure Create_GC
     (C : in out Connection; Id : GContext_Id; Drawable : XID; Values : GC_Values.Value_List)
   is
      B : Wire.Buffer;
   begin
      Start (B, 55);
      Wire.Put_U32 (B, Wire.U32 (Id));
      Wire.Put_U32 (B, Wire.U32 (Drawable));
      Wire.Put_U32 (B, GC_Values.Mask (Values));
      GC_Values.Put_Values (B, Values);
      Finish (C, B);
   end Create_GC;

   procedure Change_GC (C : in out Connection; Id : GContext_Id; Values : GC_Values.Value_List) is
      B : Wire.Buffer;
   begin
      Start (B, 56);
      Wire.Put_U32 (B, Wire.U32 (Id));
      Wire.Put_U32 (B, GC_Values.Mask (Values));
      GC_Values.Put_Values (B, Values);
      Finish (C, B);
   end Change_GC;

   procedure Free_GC (C : in out Connection; Id : GContext_Id) is
   begin
      Simple (C, 60, XID (Id));
   end Free_GC;

   procedure Clear_Area
     (C : in out Connection; W : Window_Id; Area : Rect16; Exposures : Boolean := False)
   is
      B : Wire.Buffer;
   begin
      Start (B, 61, Boolean'Pos (Exposures));
      Wire.Put_U32 (B, Wire.U32 (W));
      Put_Rect (B, Area);
      Finish (C, B);
   end Clear_Area;

   procedure Poly_Fill_Rectangle
     (C : in out Connection; Drawable : XID; GC : GContext_Id; Rects : Rect16_Array)
   is
      B : Wire.Buffer;
   begin
      Start (B, 70);
      Wire.Put_U32 (B, Wire.U32 (Drawable));
      Wire.Put_U32 (B, Wire.U32 (GC));
      for R of Rects loop
         Put_Rect (B, R);
      end loop;
      Finish (C, B);
   end Poly_Fill_Rectangle;

   procedure Image_Text_8
     (C : in out Connection; Drawable : XID; GC : GContext_Id; X, Y : Int16; Text : String)
   is
      B : Wire.Buffer;
   begin
      Start (B, 76, Wire.U8 (Text'Length));
      Wire.Put_U32 (B, Wire.U32 (Drawable));
      Wire.Put_U32 (B, Wire.U32 (GC));
      Wire.Put_I16 (B, Wire.I16 (X));
      Wire.Put_I16 (B, Wire.I16 (Y));
      Wire.Put_String (B, Text);
      Finish (C, B);
   end Image_Text_8;

   function Get_Window_Attributes
     (C : in out Connection; W : Window_Id) return Window_Attributes_Cookie
   is
      B : Wire.Buffer;
   begin
      Start (B, 3);
      Wire.Put_U32 (B, Wire.U32 (W));
      return (Seq => Finish (C, B, Has_Reply => True));
   end Get_Window_Attributes;

   function Decode_Attributes (D : Wire.Byte_Array) return Window_Attributes_Info is
     ((Visual            => Visual_Id (Wire.Get_U32 (D, 9)),
       Class             =>
         (if Wire.Get_U16 (D, 13) = 2 then Input_Only else Input_Output),
       Map               =>
         (if D (27) <= 2 then Map_State'Val (D (27)) else Unmapped),
       Override_Redirect => D (28) /= 0,
       Colormap          => Colormap_Id (Wire.Get_U32 (D, 29)),
       All_Event_Masks   => Types.Event_Mask (Wire.Get_U32 (D, 33)),
       Your_Event_Mask   => Types.Event_Mask (Wire.Get_U32 (D, 37))));

   function Attributes_Reply is new Generic_Reply (Window_Attributes_Results, Decode_Attributes);

   function Reply
     (C : in out Connection; K : Window_Attributes_Cookie) return Window_Attributes_Results.Result
   is (Attributes_Reply (C, K.Seq));

   function Get_Atom_Name (C : in out Connection; A : Atom) return Atom_Name_Cookie is
      B : Wire.Buffer;
   begin
      Start (B, 17);
      Wire.Put_U32 (B, Wire.U32 (A));
      return (Seq => Finish (C, B, Has_Reply => True));
   end Get_Atom_Name;

   function Reply (C : in out Connection; K : Atom_Name_Cookie) return String is
      R : constant Axl.Connection.Reply_Result := C.Wait_Reply (K.Seq);
   begin
      if not R.Ok then
         return "";
      end if;
      return Wire.To_String (R.Data (33 .. 32 + Natural (Wire.Get_U16 (R.Data, 9))));
   end Reply;

   procedure Set_Selection_Owner
     (C : in out Connection; Owner : Window_Id; Selection : Atom;
      Time : Timestamp := Current_Time)
   is
      B : Wire.Buffer;
   begin
      Start (B, 22);
      Wire.Put_U32 (B, Wire.U32 (Owner));
      Wire.Put_U32 (B, Wire.U32 (Selection));
      Wire.Put_U32 (B, Wire.U32 (Time));
      Finish (C, B);
   end Set_Selection_Owner;

   function Get_Selection_Owner (C : in out Connection; Selection : Atom) return Window_Cookie is
      B : Wire.Buffer;
   begin
      Start (B, 23);
      Wire.Put_U32 (B, Wire.U32 (Selection));
      return (Seq => Finish (C, B, Has_Reply => True));
   end Get_Selection_Owner;

   function Decode_Window (D : Wire.Byte_Array) return Window_Id is (Win_At (D, 9));

   function Window_Reply is new Generic_Reply (Window_Results, Decode_Window);

   function Reply (C : in out Connection; K : Window_Cookie) return Window_Results.Result is
     (Window_Reply (C, K.Seq));

   function Grab_Pointer
     (C            : in out Connection;
      Window       : Window_Id;
      Mask         : Types.Event_Mask;
      Cursor       : Cursor_Id := No_Cursor;
      Confine_To   : Window_Id := No_Window;
      Owner_Events : Boolean := False;
      Pointer_Mode : Grab_Mode := Async;
      Time         : Timestamp := Current_Time) return Grab_Cookie
   is
      B : Wire.Buffer;
   begin
      Start (B, 26, Boolean'Pos (Owner_Events));
      Wire.Put_U32 (B, Wire.U32 (Window));
      Wire.Put_U16 (B, Wire.U16 (Mask));
      Wire.Put_U8 (B, Grab_Mode'Pos (Pointer_Mode));
      Wire.Put_U8 (B, Grab_Mode'Pos (Async));
      Wire.Put_U32 (B, Wire.U32 (Confine_To));
      Wire.Put_U32 (B, Wire.U32 (Cursor));
      Wire.Put_U32 (B, Wire.U32 (Time));
      return (Seq => Finish (C, B, Has_Reply => True));
   end Grab_Pointer;

   function Decode_Grab (D : Wire.Byte_Array) return Grab_Status is
     (if D (2) <= 4 then Grab_Status'Val (D (2)) else Frozen);

   function Grab_Reply is new Generic_Reply (Grab_Results, Decode_Grab);

   function Reply (C : in out Connection; K : Grab_Cookie) return Grab_Results.Result is
     (Grab_Reply (C, K.Seq));

   procedure Ungrab_Pointer (C : in out Connection; Time : Timestamp := Current_Time) is
   begin
      Simple (C, 27, XID (Time));
   end Ungrab_Pointer;

   procedure Grab_Button
     (C            : in out Connection;
      Window       : Window_Id;
      Which        : Button;
      Modifiers    : Wire.U16;
      Mask         : Types.Event_Mask;
      Pointer_Mode : Grab_Mode := Async;
      Owner_Events : Boolean := False;
      Cursor       : Cursor_Id := No_Cursor;
      Confine_To   : Window_Id := No_Window)
   is
      B : Wire.Buffer;
   begin
      Start (B, 28, Boolean'Pos (Owner_Events));
      Wire.Put_U32 (B, Wire.U32 (Window));
      Wire.Put_U16 (B, Wire.U16 (Mask));
      Wire.Put_U8 (B, Grab_Mode'Pos (Pointer_Mode));
      Wire.Put_U8 (B, Grab_Mode'Pos (Async));
      Wire.Put_U32 (B, Wire.U32 (Confine_To));
      Wire.Put_U32 (B, Wire.U32 (Cursor));
      Wire.Put_U8 (B, Which);
      Wire.Put_U8 (B, 0);
      Wire.Put_U16 (B, Modifiers);
      Finish (C, B);
   end Grab_Button;

   procedure Ungrab_Button
     (C : in out Connection; Window : Window_Id; Which : Button; Modifiers : Wire.U16)
   is
      B : Wire.Buffer;
   begin
      Start (B, 29, Which);
      Wire.Put_U32 (B, Wire.U32 (Window));
      Wire.Put_U16 (B, Modifiers);
      Wire.Pad (B, 2);
      Finish (C, B);
   end Ungrab_Button;

   procedure Allow_Events
     (C : in out Connection; Mode : Allow_Mode; Time : Timestamp := Current_Time) is
   begin
      Simple (C, 35, XID (Time), Allow_Mode'Pos (Mode));
   end Allow_Events;

   function Query_Pointer (C : in out Connection; W : Window_Id) return Pointer_Cookie is
      B : Wire.Buffer;
   begin
      Start (B, 38);
      Wire.Put_U32 (B, Wire.U32 (W));
      return (Seq => Finish (C, B, Has_Reply => True));
   end Query_Pointer;

   function Decode_Pointer (D : Wire.Byte_Array) return Pointer_Info is
     ((Same_Screen => D (2) /= 0,
       Root        => Win_At (D, 9),
       Child       => Win_At (D, 13),
       Root_X      => I16_At (D, 17),
       Root_Y      => I16_At (D, 19),
       Win_X       => I16_At (D, 21),
       Win_Y       => I16_At (D, 23),
       Mask        => Wire.Get_U16 (D, 25)));

   function Pointer_Reply is new Generic_Reply (Pointer_Results, Decode_Pointer);

   function Reply (C : in out Connection; K : Pointer_Cookie) return Pointer_Results.Result is
     (Pointer_Reply (C, K.Seq));

   procedure Warp_Pointer
     (C : in out Connection; Destination : Window_Id; X, Y : Int16;
      Source : Window_Id := No_Window; Source_Area : Rect16 := (0, 0, 0, 0))
   is
      B : Wire.Buffer;
   begin
      Start (B, 41);
      Wire.Put_U32 (B, Wire.U32 (Source));
      Wire.Put_U32 (B, Wire.U32 (Destination));
      Put_Rect (B, Source_Area);
      Wire.Put_I16 (B, Wire.I16 (X));
      Wire.Put_I16 (B, Wire.I16 (Y));
      Finish (C, B);
   end Warp_Pointer;

   function Query_Font (C : in out Connection; Font : Font_Id) return Font_Cookie is
      B : Wire.Buffer;
   begin
      Start (B, 47);
      Wire.Put_U32 (B, Wire.U32 (Font));
      return (Seq => Finish (C, B, Has_Reply => True));
   end Query_Font;

   function Decode_Font (D : Wire.Byte_Array) return Font_Info is
     ((Ascent         => I16_At (D, 53),
       Descent        => I16_At (D, 55),
       Min_Char_Width => I16_At (D, 13),
       Max_Char_Width => I16_At (D, 29)));

   function Font_Reply is new Generic_Reply (Font_Results, Decode_Font);

   function Reply (C : in out Connection; K : Font_Cookie) return Font_Results.Result is
     (Font_Reply (C, K.Seq));

   function Query_Text_Extents
     (C : in out Connection; Font : Font_Id; Text : String) return Extents_Cookie
   is
      B : Wire.Buffer;
   begin
      Start (B, 48, Wire.U8 (Text'Length mod 2));
      Wire.Put_U32 (B, Wire.U32 (Font));
      for Ch of Text loop
         Wire.Put_U8 (B, 0);
         Wire.Put_U8 (B, Character'Pos (Ch));
      end loop;
      return (Seq => Finish (C, B, Has_Reply => True));
   end Query_Text_Extents;

   function Decode_Extents (D : Wire.Byte_Array) return Text_Extents is
     ((Font_Ascent     => I16_At (D, 9),
       Font_Descent    => I16_At (D, 11),
       Overall_Ascent  => I16_At (D, 13),
       Overall_Descent => I16_At (D, 15),
       Overall_Width   => I32_At (D, 17),
       Overall_Left    => I32_At (D, 21),
       Overall_Right   => I32_At (D, 25)));

   function Extents_Reply is new Generic_Reply (Extents_Results, Decode_Extents);

   function Reply (C : in out Connection; K : Extents_Cookie) return Extents_Results.Result is
     (Extents_Reply (C, K.Seq));

   procedure Create_Pixmap
     (C : in out Connection; Id : Pixmap_Id; Drawable : XID; Width, Height : Card16;
      Depth : Wire.U8)
   is
      B : Wire.Buffer;
   begin
      Start (B, 53, Depth);
      Wire.Put_U32 (B, Wire.U32 (Id));
      Wire.Put_U32 (B, Wire.U32 (Drawable));
      Wire.Put_U16 (B, Wire.U16 (Width));
      Wire.Put_U16 (B, Wire.U16 (Height));
      Finish (C, B);
   end Create_Pixmap;

   procedure Free_Pixmap (C : in out Connection; Id : Pixmap_Id) is
   begin
      Simple (C, 54, XID (Id));
   end Free_Pixmap;

   procedure Copy_Area
     (C : in out Connection; Source, Destination : XID; GC : GContext_Id;
      Source_X, Source_Y, Dest_X, Dest_Y : Int16; Width, Height : Card16)
   is
      B : Wire.Buffer;
   begin
      Start (B, 62);
      Wire.Put_U32 (B, Wire.U32 (Source));
      Wire.Put_U32 (B, Wire.U32 (Destination));
      Wire.Put_U32 (B, Wire.U32 (GC));
      Wire.Put_I16 (B, Wire.I16 (Source_X));
      Wire.Put_I16 (B, Wire.I16 (Source_Y));
      Wire.Put_I16 (B, Wire.I16 (Dest_X));
      Wire.Put_I16 (B, Wire.I16 (Dest_Y));
      Wire.Put_U16 (B, Wire.U16 (Width));
      Wire.Put_U16 (B, Wire.U16 (Height));
      Finish (C, B);
   end Copy_Area;

   procedure Image_Text_16
     (C : in out Connection; Drawable : XID; GC : GContext_Id; X, Y : Int16;
      Text : Wide_String)
   is
      B : Wire.Buffer;
   begin
      Start (B, 77, Wire.U8 (Text'Length));
      Wire.Put_U32 (B, Wire.U32 (Drawable));
      Wire.Put_U32 (B, Wire.U32 (GC));
      Wire.Put_I16 (B, Wire.I16 (X));
      Wire.Put_I16 (B, Wire.I16 (Y));
      for Ch of Text loop
         Wire.Put_U8 (B, Wire.U8 (Wide_Character'Pos (Ch) / 256));
         Wire.Put_U8 (B, Wire.U8 (Wide_Character'Pos (Ch) mod 256));
      end loop;
      Finish (C, B);
   end Image_Text_16;

   function Alloc_Color
     (C : in out Connection; Colormap : Colormap_Id; Red, Green, Blue : Wire.U16)
      return Color_Cookie
   is
      B : Wire.Buffer;
   begin
      Start (B, 84);
      Wire.Put_U32 (B, Wire.U32 (Colormap));
      Wire.Put_U16 (B, Red);
      Wire.Put_U16 (B, Green);
      Wire.Put_U16 (B, Blue);
      Wire.Pad (B, 2);
      return (Seq => Finish (C, B, Has_Reply => True));
   end Alloc_Color;

   function Decode_Color (D : Wire.Byte_Array) return Color_Info is
     ((Red   => Wire.Get_U16 (D, 9),
       Green => Wire.Get_U16 (D, 11),
       Blue  => Wire.Get_U16 (D, 13),
       Pixel => Card32 (Wire.Get_U32 (D, 17))));

   function Color_Reply is new Generic_Reply (Color_Results, Decode_Color);

   function Reply (C : in out Connection; K : Color_Cookie) return Color_Results.Result is
     (Color_Reply (C, K.Seq));

   procedure Create_Glyph_Cursor
     (C                : in out Connection;
      Id               : Cursor_Id;
      Font             : Font_Id;
      Glyph            : Wire.U16;
      Fore_R, Fore_G, Fore_B : Wire.U16 := 0;
      Back_R, Back_G, Back_B : Wire.U16 := 16#FFFF#)
   is
      B : Wire.Buffer;
   begin
      Start (B, 94);
      Wire.Put_U32 (B, Wire.U32 (Id));
      Wire.Put_U32 (B, Wire.U32 (Font));
      Wire.Put_U32 (B, Wire.U32 (Font));
      Wire.Put_U16 (B, Glyph);
      Wire.Put_U16 (B, Glyph + 1);
      Wire.Put_U16 (B, Fore_R);
      Wire.Put_U16 (B, Fore_G);
      Wire.Put_U16 (B, Fore_B);
      Wire.Put_U16 (B, Back_R);
      Wire.Put_U16 (B, Back_G);
      Wire.Put_U16 (B, Back_B);
      Finish (C, B);
   end Create_Glyph_Cursor;

   function Query_Extension (C : in out Connection; Name : String) return Extension_Cookie is
      B : Wire.Buffer;
   begin
      Start (B, 98);
      Wire.Put_U16 (B, Name'Length);
      Wire.Put_U16 (B, 0);
      Wire.Put_String (B, Name);
      return (Seq => Finish (C, B, Has_Reply => True));
   end Query_Extension;

   function Decode_Extension (D : Wire.Byte_Array) return Extension_Info is
     ((Present     => D (9) /= 0,
       Major       => D (10),
       First_Event => D (11),
       First_Error => D (12)));

   function Extension_Reply is new Generic_Reply (Extension_Results, Decode_Extension);

   function Reply (C : in out Connection; K : Extension_Cookie) return Extension_Results.Result is
     (Extension_Reply (C, K.Seq));

   procedure Kill_Client (C : in out Connection; Resource : XID) is
   begin
      Simple (C, 113, Resource);
   end Kill_Client;

end Axl.Requests;
