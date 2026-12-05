package body Axl.Ext.Randr is

   use type Wire.U8;
   use type Events.Event_Kind;

   Query_Version_Minor : constant := 0;
   Select_Input_Minor  : constant := 4;
   Get_Monitors_Minor  : constant := 42;

   procedure Init (C : in out Axl.Connection.Connection; R : out Randr_State) is
      Ext : constant Requests.Extension_Results.Result :=
        Requests.Reply (C, Requests.Query_Extension (C, "RANDR"));
   begin
      R := (Extension => <>, Major => 0, Minor => 0);
      if not Ext.Ok or else not Ext.Value.Present then
         return;
      end if;
      R.Extension := Ext.Value;

      declare
         B : Wire.Buffer;
      begin
         Wire.Put_U8 (B, R.Extension.Major);
         Wire.Put_U8 (B, Query_Version_Minor);
         Wire.Put_U16 (B, 3);
         Wire.Put_U32 (B, 1);
         Wire.Put_U32 (B, 5);
         declare
            V : constant Axl.Connection.Reply_Result :=
              C.Wait_Reply (C.Send (Wire.Contents (B), Has_Reply => True));
         begin
            if V.Ok then
               R.Major := Natural (Wire.Get_U32 (V.Data, 9));
               R.Minor := Natural (Wire.Get_U32 (V.Data, 13));
            end if;
         end;
      end;
   end Init;

   function Get_Monitors
     (C : in out Axl.Connection.Connection; R : Randr_State; Root : Window_Id)
      return Monitor_Vectors.Vector
   is
      B      : Wire.Buffer;
      Result : Monitor_Vectors.Vector;
   begin
      Wire.Put_U8 (B, R.Extension.Major);
      Wire.Put_U8 (B, Get_Monitors_Minor);
      Wire.Put_U16 (B, 3);
      Wire.Put_U32 (B, Wire.U32 (Root));
      Wire.Put_U8 (B, 1);
      Wire.Pad (B, 3);
      declare
         V : constant Axl.Connection.Reply_Result :=
           C.Wait_Reply (C.Send (Wire.Contents (B), Has_Reply => True));
         Pos : Positive := 33;
      begin
         if not V.Ok then
            return Result;
         end if;
         for I in 1 .. Natural (Wire.Get_U32 (V.Data, 13)) loop
            declare
               M : constant Monitor_Info :=
                 (Name      => Atom (Wire.Get_U32 (V.Data, Pos)),
                  Primary   => V.Data (Pos + 4) /= 0,
                  Automatic => V.Data (Pos + 5) /= 0,
                  Area      => (Int16 (Wire.Get_I16 (V.Data, Pos + 8)),
                                Int16 (Wire.Get_I16 (V.Data, Pos + 10)),
                                Card16 (Wire.Get_U16 (V.Data, Pos + 12)),
                                Card16 (Wire.Get_U16 (V.Data, Pos + 14))),
                  Width_Mm  => Card32 (Wire.Get_U32 (V.Data, Pos + 16)),
                  Height_Mm => Card32 (Wire.Get_U32 (V.Data, Pos + 20)));
            begin
               Result.Append (M);
            end;
            Pos := Pos + 24 + 4 * Natural (Wire.Get_U16 (V.Data, Pos + 6));
         end loop;
      exception
         when Constraint_Error =>
            raise Protocol_Error with "malformed RRGetMonitors reply";
      end;
      return Result;
   end Get_Monitors;

   procedure Select_Input
     (C : in out Axl.Connection.Connection; R : Randr_State; W : Window_Id; Mask : Wire.U16)
   is
      B : Wire.Buffer;
   begin
      Wire.Put_U8 (B, R.Extension.Major);
      Wire.Put_U8 (B, Select_Input_Minor);
      Wire.Put_U16 (B, 3);
      Wire.Put_U32 (B, Wire.U32 (W));
      Wire.Put_U16 (B, Mask);
      Wire.Pad (B, 2);
      C.Send (Wire.Contents (B));
   end Select_Input;

   function Code_Of (E : Events.Event) return Wire.U8 is (E.Raw (1) and 16#7F#);

   function Is_Screen_Change (R : Randr_State; E : Events.Event) return Boolean is
     (R.Extension.Present
      and then E.Kind = Events.Extension_Event
      and then Code_Of (E) = R.Extension.First_Event);

   function Is_Notify (R : Randr_State; E : Events.Event) return Boolean is
     (R.Extension.Present
      and then E.Kind = Events.Extension_Event
      and then Code_Of (E) = R.Extension.First_Event + 1);

end Axl.Ext.Randr;
