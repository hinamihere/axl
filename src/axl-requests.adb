package body Axl.Requests is

   use type Wire.U8;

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

   function Reply (C : in out Connection; K : Geometry_Cookie) return Geometry_Results.Result is
      R : constant Axl.Connection.Reply_Result := C.Wait_Reply (K.Seq);
   begin
      if not R.Ok then
         return (Ok => False, Error => R.Error);
      end if;
      return (Ok    => True,
              Value => (Root         => Window_Id (Wire.Get_U32 (R.Data, 9)),
                        Depth        => R.Data (2),
                        Area         => Rect_At (R.Data, 13),
                        Border_Width => Card16 (Wire.Get_U16 (R.Data, 21))));
   end Reply;

   function Query_Tree (C : in out Connection; W : Window_Id) return Tree_Cookie is
      B : Wire.Buffer;
   begin
      Start (B, 15);
      Wire.Put_U32 (B, Wire.U32 (W));
      return (Seq => Finish (C, B, Has_Reply => True));
   end Query_Tree;

   function Reply (C : in out Connection; K : Tree_Cookie) return Tree_Results.Result is
      R : constant Axl.Connection.Reply_Result := C.Wait_Reply (K.Seq);
      T : Tree_Info;
   begin
      if not R.Ok then
         return (Ok => False, Error => R.Error);
      end if;
      T.Root := Window_Id (Wire.Get_U32 (R.Data, 9));
      T.Parent := Window_Id (Wire.Get_U32 (R.Data, 13));
      for I in 1 .. Natural (Wire.Get_U16 (R.Data, 17)) loop
         T.Children.Append (Window_Id (Wire.Get_U32 (R.Data, 33 + 4 * (I - 1))));
      end loop;
      return (Ok => True, Value => T);
   end Reply;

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

   function Reply (C : in out Connection; K : Atom_Cookie) return Atom_Results.Result is
      R : constant Axl.Connection.Reply_Result := C.Wait_Reply (K.Seq);
   begin
      if not R.Ok then
         return (Ok => False, Error => R.Error);
      end if;
      return (Ok => True, Value => Atom (Wire.Get_U32 (R.Data, 9)));
   end Reply;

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

   function Reply (C : in out Connection; K : Property_Cookie) return Property_Results.Result is
      R : constant Axl.Connection.Reply_Result := C.Wait_Reply (K.Seq);
      P : Property_Info;
   begin
      if not R.Ok then
         return (Ok => False, Error => R.Error);
      end if;
      if R.Data (2) not in 0 | 8 | 16 | 32 then
         raise Protocol_Error with "bad property format";
      end if;
      P.Format := Property_Format (R.Data (2));
      P.Typ := Atom (Wire.Get_U32 (R.Data, 9));
      P.Bytes_After := Card32 (Wire.Get_U32 (R.Data, 13));
      declare
         Units : constant Natural := Natural (Wire.Get_U32 (R.Data, 17));
         Bytes : constant Natural := Units * Natural (P.Format) / 8;
      begin
         if 32 + Bytes > R.Data'Length then
            raise Protocol_Error with "truncated property reply";
         end if;
         for I in 1 .. Bytes loop
            P.Value.Append (R.Data (32 + I));
         end loop;
      end;
      return (Ok => True, Value => P);
   end Reply;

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

   procedure Kill_Client (C : in out Connection; Resource : XID) is
   begin
      Simple (C, 113, Resource);
   end Kill_Client;

end Axl.Requests;
