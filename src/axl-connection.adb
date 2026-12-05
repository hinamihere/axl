with Ada.Assertions;
with Ada.Environment_Variables;
with Ada.Streams;
with Axl.Auth;

package body Axl.Connection is

   use type Ada.Streams.Stream_Element_Offset;
   use type GNAT.Sockets.Socket_Type;
   use type Wire.U16;
   use type Wire.Byte_Array;
   use type Interfaces.Unsigned_32;

   procedure Write_All (C : Connection; Data : Wire.Byte_Array) is
      Raw  : Ada.Streams.Stream_Element_Array (1 .. Data'Length);
      From : Ada.Streams.Stream_Element_Offset := Raw'First;
      Last : Ada.Streams.Stream_Element_Offset;
   begin
      for I in Raw'Range loop
         Raw (I) := Ada.Streams.Stream_Element (Data (Data'First + Natural (I - 1)));
      end loop;
      while From <= Raw'Last loop
         GNAT.Sockets.Send_Socket (C.Socket, Raw (From .. Raw'Last), Last);
         if Last < From then
            raise Connection_Error with "X server closed the connection";
         end if;
         From := Last + 1;
      end loop;
   exception
      when E : GNAT.Sockets.Socket_Error =>
         raise Connection_Error with "write failed: " & GNAT.Sockets.Resolve_Exception (E)'Image;
   end Write_All;

   function Read_Exact (C : Connection; N : Natural) return Wire.Byte_Array is
      Raw  : Ada.Streams.Stream_Element_Array (1 .. Ada.Streams.Stream_Element_Offset (N));
      From : Ada.Streams.Stream_Element_Offset := Raw'First;
      Last : Ada.Streams.Stream_Element_Offset;
      R    : Wire.Byte_Array (1 .. N);
   begin
      while From <= Raw'Last loop
         GNAT.Sockets.Receive_Socket (C.Socket, Raw (From .. Raw'Last), Last);
         if Last < From then
            raise Connection_Error with "X server closed the connection";
         end if;
         From := Last + 1;
      end loop;
      for I in R'Range loop
         R (I) := Wire.U8 (Raw (Ada.Streams.Stream_Element_Offset (I)));
      end loop;
      return R;
   exception
      when E : GNAT.Sockets.Socket_Error =>
         raise Connection_Error with "read failed: " & GNAT.Sockets.Resolve_Exception (E)'Image;
   end Read_Exact;

   function Try_Connect (Path : String) return GNAT.Sockets.Socket_Type is
      S : GNAT.Sockets.Socket_Type;
   begin
      GNAT.Sockets.Create_Socket (S, GNAT.Sockets.Family_Unix, GNAT.Sockets.Socket_Stream);
      begin
         GNAT.Sockets.Connect_Socket (S, GNAT.Sockets.Unix_Socket_Address (Path));
      exception
         when GNAT.Sockets.Socket_Error =>
            GNAT.Sockets.Close_Socket (S);
            return GNAT.Sockets.No_Socket;
      end;
      return S;
   end Try_Connect;

   function Setup_Request (Creds : Auth.Credentials) return Wire.Byte_Array is
      B : Wire.Buffer;
   begin
      Wire.Put_U8 (B, 16#6C#);
      Wire.Put_U8 (B, 0);
      Wire.Put_U16 (B, 11);
      Wire.Put_U16 (B, 0);
      if Creds.Has_Cookie then
         Wire.Put_U16 (B, Auth.Cookie_Name'Length);
         Wire.Put_U16 (B, Creds.Cookie'Length);
         Wire.Put_U16 (B, 0);
         Wire.Put_String (B, Auth.Cookie_Name);
         Wire.Pad_To_4 (B);
         Wire.Put_Bytes (B, Creds.Cookie);
         Wire.Pad_To_4 (B);
      else
         Wire.Put_U16 (B, 0);
         Wire.Put_U16 (B, 0);
         Wire.Put_U16 (B, 0);
      end if;
      return Wire.Contents (B);
   end Setup_Request;

   function Parse_Setup (D : Wire.Byte_Array) return Setup_Info is
      Info       : Setup_Info;
      Vendor_Len : constant Natural := Natural (Wire.Get_U16 (D, 25));
      Screens    : constant Natural := Natural (Wire.Get_U8 (D, 29));
      Formats    : constant Natural := Natural (Wire.Get_U8 (D, 30));
      Pos        : Positive := 41 + Vendor_Len + Wire.Pad_Size (Vendor_Len) + 8 * Formats;
   begin
      Info.Release := Card32 (Wire.Get_U32 (D, 9));
      Info.Resource_Id_Base := Card32 (Wire.Get_U32 (D, 13));
      Info.Resource_Id_Mask := Card32 (Wire.Get_U32 (D, 17));
      Info.Max_Request_Length := Natural (Wire.Get_U16 (D, 27));
      Info.Min_Keycode := Keycode (Wire.Get_U8 (D, 35));
      Info.Max_Keycode := Keycode (Wire.Get_U8 (D, 36));
      Info.Screen_Count := Natural'Min (Screens, Max_Screens);

      for I in 1 .. Screens loop
         declare
            Depths : constant Natural := Natural (Wire.Get_U8 (D, Pos + 39));
         begin
            if I <= Max_Screens then
               Info.Screens (I) :=
                 (Root             => Window_Id (Wire.Get_U32 (D, Pos)),
                  Default_Colormap => Colormap_Id (Wire.Get_U32 (D, Pos + 4)),
                  White_Pixel      => Card32 (Wire.Get_U32 (D, Pos + 8)),
                  Black_Pixel      => Card32 (Wire.Get_U32 (D, Pos + 12)),
                  Width_Px         => Card16 (Wire.Get_U16 (D, Pos + 20)),
                  Height_Px        => Card16 (Wire.Get_U16 (D, Pos + 22)),
                  Width_Mm         => Card16 (Wire.Get_U16 (D, Pos + 24)),
                  Height_Mm        => Card16 (Wire.Get_U16 (D, Pos + 26)),
                  Root_Visual      => Visual_Id (Wire.Get_U32 (D, Pos + 32)),
                  Root_Depth       => Wire.Get_U8 (D, Pos + 38));
            end if;
            Pos := Pos + 40;
            for J in 1 .. Depths loop
               Pos := Pos + 8 + 24 * Natural (Wire.Get_U16 (D, Pos + 2));
            end loop;
         end;
      end loop;
      return Info;
   exception
      when Constraint_Error | Ada.Assertions.Assertion_Error =>
         raise Protocol_Error with "malformed setup reply";
   end Parse_Setup;

   procedure Open (C : in out Connection; Display_Name : String := "") is
      package Env renames Ada.Environment_Variables;
      Name : constant String :=
        (if Display_Name /= "" then Display_Name
         elsif Env.Exists ("DISPLAY") then Env.Value ("DISPLAY")
         else "");
   begin
      if Name = "" then
         raise Connection_Error with "DISPLAY is not set";
      end if;

      declare
         D    : constant Auth.Display_Info := Auth.Parse_Display (Name);
         Path : constant String := Auth.Socket_Path (D);
      begin
         C.Socket := Try_Connect (ASCII.NUL & Path);
         if C.Socket = GNAT.Sockets.No_Socket then
            C.Socket := Try_Connect (Path);
         end if;
         if C.Socket = GNAT.Sockets.No_Socket then
            raise Connection_Error with "cannot connect to " & Path;
         end if;

         Write_All (C, Setup_Request (Auth.Load (D.Display)));

         declare
            Head   : constant Wire.Byte_Array := Read_Exact (C, 8);
            Status : constant Wire.U8 := Head (1);
            Rest   : constant Wire.Byte_Array :=
              Read_Exact (C, 4 * Natural (Wire.Get_U16 (Head, 7)));
         begin
            if Status /= 1 then
               declare
                  Len : constant Natural :=
                    (if Status = 0 then Natural (Head (2)) else Rest'Length);
               begin
                  GNAT.Sockets.Close_Socket (C.Socket);
                  raise Connection_Error with "X server refused connection: "
                    & Wire.To_String (Rest (1 .. Natural'Min (Len, Rest'Length)));
               end;
            end if;
            C.Info := Parse_Setup (Head & Rest);
         end;

         if D.Screen + 1 > C.Info.Screen_Count then
            GNAT.Sockets.Close_Socket (C.Socket);
            raise Connection_Error with "no such screen in " & Name;
         end if;
         C.Screen := D.Screen + 1;
      end;

      C.Open := True;
      C.Next_Id := 1;
      C.Sent := 0;
   end Open;

   procedure Close (C : in out Connection) is
   begin
      if C.Open then
         begin
            Flush (C);
         exception
            when Connection_Error =>
               null;
         end;
         GNAT.Sockets.Close_Socket (C.Socket);
         C.Open := False;
      end if;
      C.Events.Clear;
      C.Replies.Clear;
      C.Pending.Clear;
   end Close;

   function Is_Open (C : Connection) return Boolean is (C.Open);

   function Setup (C : Connection) return Setup_Info is (C.Info);

   function Screen_Number (C : Connection) return Positive is (C.Screen);

   function Default_Screen (C : Connection) return Screen_Info is (C.Info.Screens (C.Screen));

   function New_Id (C : in out Connection) return XID is
      Mask  : constant Interfaces.Unsigned_32 := Interfaces.Unsigned_32 (C.Info.Resource_Id_Mask);
      Shift : Natural := 0;
   begin
      while Shift < 32 and then (Interfaces.Shift_Right (Mask, Shift) and 1) = 0 loop
         Shift := Shift + 1;
      end loop;
      if Interfaces.Unsigned_32 (C.Next_Id) > Interfaces.Shift_Right (Mask, Shift) then
         raise Protocol_Error with "XID space exhausted";
      end if;
      return Id : constant XID :=
        XID (Interfaces.Unsigned_32 (C.Info.Resource_Id_Base)
             or Interfaces.Shift_Left (Interfaces.Unsigned_32 (C.Next_Id), Shift))
      do
         C.Next_Id := C.Next_Id + 1;
      end return;
   end New_Id;

   function Send
     (C : in out Connection; Request : Wire.Byte_Array; Has_Reply : Boolean)
      return Sequence_Number
   is
   begin
      if Request'Length / 4 > C.Info.Max_Request_Length then
         raise Protocol_Error with "request too long";
      end if;
      if Request'Length > Wire.Room (C.Out_Buf) then
         Flush (C);
      end if;
      if Request'Length > Wire.Room (C.Out_Buf) then
         Write_All (C, Request);
      else
         Wire.Put_Bytes (C.Out_Buf, Request);
      end if;

      C.Sent := C.Sent + 1;
      C.Recent (Natural (C.Sent mod Ring_Size)) :=
        (Seq => C.Sent, Opcode => Request (Request'First));
      if Has_Reply then
         C.Pending.Insert (C.Sent);
      end if;
      return C.Sent;
   end Send;

   procedure Send (C : in out Connection; Request : Wire.Byte_Array) is
      Seq : constant Sequence_Number := Send (C, Request, Has_Reply => False);
      pragma Unreferenced (Seq);
   begin
      null;
   end Send;

   procedure Flush (C : in out Connection) is
   begin
      if C.Out_Buf.Length > 0 then
         Write_All (C, Wire.Contents (C.Out_Buf));
         Wire.Clear (C.Out_Buf);
      end if;
   end Flush;

   function Widen (C : Connection; Short : Wire.U16) return Sequence_Number is
      Low : constant Wire.U16 := Wire.U16 (C.Sent mod 65_536);
   begin
      return C.Sent - Sequence_Number (Wire.U16'(Low - Short));
   end Widen;

   function To_Error (M : Message; Sequence : Sequence_Number) return Error_Info is
     ((Code      => M (2),
       Sequence  => Sequence,
       Bad_Value => Card32 (Wire.Get_U32 (M, 5)),
       Minor     => Wire.Get_U16 (M, 9),
       Major     => M (11)));

   Generic_Event : constant := 35;

   procedure Read_One (C : in out Connection) is
      M    : constant Message := Read_Exact (C, 32);
      Kind : constant Wire.U8 := M (1) and 16#7F#;
   begin
      if Kind = 1 then
         declare
            Extra : constant Wire.Byte_Array :=
              Read_Exact (C, 4 * Natural (Wire.Get_U32 (M, 5)));
            Seq   : constant Sequence_Number := Widen (C, Wire.Get_U16 (M, 3));
         begin
            if C.Pending.Contains (Seq) then
               C.Replies.Include
                 (Seq, (Ok => True, Length => 32 + Extra'Length, Data => M & Extra));
            end if;
         end;
      elsif Kind = 0 then
         declare
            Seq : constant Sequence_Number := Widen (C, Wire.Get_U16 (M, 3));
         begin
            if C.Pending.Contains (Seq) then
               C.Replies.Include (Seq, (Ok => False, Length => 0, Error => To_Error (M, Seq)));
            else
               C.Events.Append (M);
            end if;
         end;
      elsif Kind = Generic_Event then
         declare
            Extra : constant Wire.Byte_Array := Read_Exact (C, 4 * Natural (Wire.Get_U32 (M, 5)));
            pragma Unreferenced (Extra);
         begin
            C.Events.Append (M);
         end;
      else
         C.Events.Append (M);
      end if;
   end Read_One;

   function Wait_Reply (C : in out Connection; Seq : Sequence_Number) return Reply_Result is
   begin
      if not C.Pending.Contains (Seq) then
         raise Program_Error with "no reply expected for sequence" & Seq'Image;
      end if;
      Flush (C);
      while not C.Replies.Contains (Seq) loop
         Read_One (C);
      end loop;
      return R : constant Reply_Result := C.Replies.Element (Seq) do
         C.Replies.Delete (Seq);
         C.Pending.Delete (Seq);
      end return;
   end Wait_Reply;

   procedure Wait_Event (C : in out Connection; M : out Message) is
   begin
      Flush (C);
      while C.Events.Is_Empty loop
         Read_One (C);
      end loop;
      M := C.Events.First_Element;
      C.Events.Delete_First;
   end Wait_Event;

   function Available (C : Connection) return Natural is
      Req : GNAT.Sockets.Request_Type (GNAT.Sockets.N_Bytes_To_Read);
   begin
      GNAT.Sockets.Control_Socket (C.Socket, Req);
      return Req.Size;
   end Available;

   function Poll_Event (C : in out Connection; M : out Message) return Boolean is
   begin
      Flush (C);
      while C.Events.Is_Empty and then Available (C) >= 32 loop
         Read_One (C);
      end loop;
      if C.Events.Is_Empty then
         M := [others => 0];
         return False;
      end if;
      M := C.Events.First_Element;
      C.Events.Delete_First;
      return True;
   end Poll_Event;

   function Last_Sequence (C : Connection) return Sequence_Number is (C.Sent);

   function Request_Opcode (C : Connection; Seq : Sequence_Number) return Wire.U8 is
      E : constant Ring_Entry := C.Recent (Natural (Seq mod Ring_Size));
   begin
      return (if E.Seq = Seq then E.Opcode else 0);
   end Request_Opcode;

   procedure Sync (C : in out Connection) is
      Get_Input_Focus : constant Wire.Byte_Array := [43, 0, 1, 0];
      R : constant Reply_Result := Wait_Reply (C, Send (C, Get_Input_Focus, Has_Reply => True));
      pragma Unreferenced (R);
   begin
      null;
   end Sync;

   function Socket_Fd (C : Connection) return Integer is (GNAT.Sockets.To_C (C.Socket));

end Axl.Connection;
