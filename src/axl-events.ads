with Axl.Connection;
with Axl.Types;
with Axl.Wire;

package Axl.Events is

   use Axl.Types;
   use type Wire.U16;

   type Event_Kind is
     (Key_Press, Key_Release, Button_Press, Button_Release, Motion_Notify,
      Enter_Notify, Leave_Notify, Focus_In, Focus_Out, Expose,
      Create_Notify, Destroy_Notify, Unmap_Notify, Map_Notify, Map_Request,
      Reparent_Notify, Configure_Notify, Configure_Request,
      Property_Notify, Selection_Clear, Client_Message, Mapping_Notify,
      X_Error, Extension_Event, Unknown);

   subtype Client_Data is Wire.Byte_Array (1 .. 20);

   type Event (Kind : Event_Kind := Unknown) is record
      Sequence  : Connection.Sequence_Number := 0;
      Synthetic : Boolean := False;
      Window    : Window_Id := No_Window;
      Time      : Timestamp := No_Time;
      case Kind is
         when Key_Press | Key_Release | Button_Press | Button_Release | Motion_Notify
            | Enter_Notify | Leave_Notify =>
            Detail         : Wire.U8 := 0;
            Root           : Window_Id := No_Window;
            Child          : Window_Id := No_Window;
            Root_X, Root_Y : Int16 := 0;
            Event_X        : Int16 := 0;
            Event_Y        : Int16 := 0;
            State          : Wire.U16 := 0;
            Same_Screen    : Boolean := False;
            Crossing_Mode  : Wire.U8 := 0;
         when Focus_In | Focus_Out =>
            Focus_Detail : Wire.U8 := 0;
            Focus_Mode   : Wire.U8 := 0;
         when Expose =>
            Area  : Rect16;
            Count : Card16 := 0;
         when Create_Notify | Destroy_Notify | Unmap_Notify | Map_Notify | Map_Request
            | Reparent_Notify | Configure_Notify | Configure_Request =>
            Parent            : Window_Id := No_Window;
            Geometry          : Rect16;
            Border_Width      : Card16 := 0;
            Override_Redirect : Boolean := False;
            From_Configure    : Boolean := False;
            Sibling           : Window_Id := No_Window;
            Stack_Mode        : Stack_Mode_Kind := Above;
            Value_Mask        : Wire.U16 := 0;
         when Property_Notify =>
            Property : Atom := No_Atom;
            Deleted  : Boolean := False;
         when Selection_Clear =>
            Selection : Atom := No_Atom;
         when Client_Message =>
            Format       : Wire.U8 := 0;
            Message_Type : Atom := No_Atom;
            Data         : Client_Data := [others => 0];
         when Mapping_Notify =>
            Request       : Wire.U8 := 0;
            First_Keycode : Wire.U8 := 0;
            Keycode_Count : Wire.U8 := 0;
         when X_Error =>
            Error : Connection.Error_Info;
         when Extension_Event | Unknown =>
            Raw : Connection.Message := [others => 0];
      end case;
   end record;

   function Decode (C : Connection.Connection; M : Connection.Message) return Event;

   function Data32 (E : Event; Index : Positive) return Wire.U32
   with Pre => E.Kind = Client_Message and then Index <= 5;

   Config_X            : constant Wire.U16 := 2**0;
   Config_Y            : constant Wire.U16 := 2**1;
   Config_Width        : constant Wire.U16 := 2**2;
   Config_Height       : constant Wire.U16 := 2**3;
   Config_Border_Width : constant Wire.U16 := 2**4;
   Config_Sibling      : constant Wire.U16 := 2**5;
   Config_Stack_Mode   : constant Wire.U16 := 2**6;

end Axl.Events;
