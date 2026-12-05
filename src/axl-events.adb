package body Axl.Events is

   use type Wire.U8;

   function U8 (M : Connection.Message; Offset : Natural) return Wire.U8 is (M (Offset + 1));

   function U16 (M : Connection.Message; Offset : Natural) return Wire.U16 is
     (Wire.Get_U16 (M, Offset + 1));

   function U32 (M : Connection.Message; Offset : Natural) return Wire.U32 is
     (Wire.Get_U32 (M, Offset + 1));

   function I16 (M : Connection.Message; Offset : Natural) return Int16 is
     (Int16 (Wire.Get_I16 (M, Offset + 1)));

   function C16 (M : Connection.Message; Offset : Natural) return Card16 is
     (Card16 (U16 (M, Offset)));

   function Win (M : Connection.Message; Offset : Natural) return Window_Id is
     (Window_Id (U32 (M, Offset)));

   function Bool (M : Connection.Message; Offset : Natural) return Boolean is
     (U8 (M, Offset) /= 0);

   function Kind_Of (Code : Wire.U8) return Event_Kind is
     (case Code is
         when 0      => X_Error,
         when 2      => Key_Press,
         when 3      => Key_Release,
         when 4      => Button_Press,
         when 5      => Button_Release,
         when 6      => Motion_Notify,
         when 7      => Enter_Notify,
         when 8      => Leave_Notify,
         when 9      => Focus_In,
         when 10     => Focus_Out,
         when 12     => Expose,
         when 16     => Create_Notify,
         when 17     => Destroy_Notify,
         when 18     => Unmap_Notify,
         when 19     => Map_Notify,
         when 20     => Map_Request,
         when 21     => Reparent_Notify,
         when 22     => Configure_Notify,
         when 23     => Configure_Request,
         when 28     => Property_Notify,
         when 29     => Selection_Clear,
         when 33     => Client_Message,
         when 34     => Mapping_Notify,
         when 64 .. 127 => Extension_Event,
         when others => Unknown);

   function Stack_Mode_Of (V : Wire.U8) return Stack_Mode_Kind is
     (if V <= Stack_Mode_Kind'Pos (Stack_Mode_Kind'Last)
      then Stack_Mode_Kind'Val (V) else Above);

   function Decode (C : Connection.Connection; M : Connection.Message) return Event is
      Code : constant Wire.U8 := M (1) and 16#7F#;
      Kind : constant Event_Kind := Kind_Of (Code);
      E    : Event (Kind);
   begin
      E.Synthetic := (M (1) and 16#80#) /= 0;
      E.Sequence := C.Widen (U16 (M, 2));

      case E.Kind is
         when Key_Press | Key_Release | Button_Press | Button_Release | Motion_Notify
            | Enter_Notify | Leave_Notify =>
            E.Detail := U8 (M, 1);
            E.Time := Timestamp (U32 (M, 4));
            E.Root := Win (M, 8);
            E.Window := Win (M, 12);
            E.Child := Win (M, 16);
            E.Root_X := I16 (M, 20);
            E.Root_Y := I16 (M, 22);
            E.Event_X := I16 (M, 24);
            E.Event_Y := I16 (M, 26);
            E.State := U16 (M, 28);
            if E.Kind in Enter_Notify | Leave_Notify then
               E.Crossing_Mode := U8 (M, 30);
               E.Same_Screen := (U8 (M, 31) and 2) /= 0;
            else
               E.Same_Screen := Bool (M, 30);
            end if;
         when Focus_In | Focus_Out =>
            E.Focus_Detail := U8 (M, 1);
            E.Window := Win (M, 4);
            E.Focus_Mode := U8 (M, 8);
         when Expose =>
            E.Window := Win (M, 4);
            E.Area := (I16 (M, 8), I16 (M, 10), C16 (M, 12), C16 (M, 14));
            E.Count := C16 (M, 16);
         when Create_Notify =>
            E.Parent := Win (M, 4);
            E.Window := Win (M, 8);
            E.Geometry := (I16 (M, 12), I16 (M, 14), C16 (M, 16), C16 (M, 18));
            E.Border_Width := C16 (M, 20);
            E.Override_Redirect := Bool (M, 22);
         when Destroy_Notify =>
            E.Parent := Win (M, 4);
            E.Window := Win (M, 8);
         when Unmap_Notify =>
            E.Parent := Win (M, 4);
            E.Window := Win (M, 8);
            E.From_Configure := Bool (M, 12);
         when Map_Notify =>
            E.Parent := Win (M, 4);
            E.Window := Win (M, 8);
            E.Override_Redirect := Bool (M, 12);
         when Map_Request =>
            E.Parent := Win (M, 4);
            E.Window := Win (M, 8);
         when Reparent_Notify =>
            E.Window := Win (M, 8);
            E.Parent := Win (M, 12);
            E.Geometry := (I16 (M, 16), I16 (M, 18), 0, 0);
            E.Override_Redirect := Bool (M, 20);
         when Configure_Notify =>
            E.Parent := Win (M, 4);
            E.Window := Win (M, 8);
            E.Sibling := Win (M, 12);
            E.Geometry := (I16 (M, 16), I16 (M, 18), C16 (M, 20), C16 (M, 22));
            E.Border_Width := C16 (M, 24);
            E.Override_Redirect := Bool (M, 26);
         when Configure_Request =>
            E.Stack_Mode := Stack_Mode_Of (U8 (M, 1));
            E.Parent := Win (M, 4);
            E.Window := Win (M, 8);
            E.Sibling := Win (M, 12);
            E.Geometry := (I16 (M, 16), I16 (M, 18), C16 (M, 20), C16 (M, 22));
            E.Border_Width := C16 (M, 24);
            E.Value_Mask := U16 (M, 26);
         when Property_Notify =>
            E.Window := Win (M, 4);
            E.Property := Atom (U32 (M, 8));
            E.Time := Timestamp (U32 (M, 12));
            E.Deleted := Bool (M, 16);
         when Selection_Clear =>
            E.Time := Timestamp (U32 (M, 4));
            E.Window := Win (M, 8);
            E.Selection := Atom (U32 (M, 12));
         when Client_Message =>
            E.Format := U8 (M, 1);
            E.Window := Win (M, 4);
            E.Message_Type := Atom (U32 (M, 8));
            E.Data := M (13 .. 32);
         when Mapping_Notify =>
            E.Request := U8 (M, 4);
            E.First_Keycode := U8 (M, 5);
            E.Keycode_Count := U8 (M, 6);
         when X_Error =>
            E.Error := Connection.To_Error (M, E.Sequence);
         when Extension_Event | Unknown =>
            E.Raw := M;
      end case;
      return E;
   end Decode;

   function Data32 (E : Event; Index : Positive) return Wire.U32 is
     (Wire.Get_U32 (E.Data, 4 * (Index - 1) + 1));

end Axl.Events;
