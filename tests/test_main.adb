with Ada.Command_Line;
with Ada.Numerics.Discrete_Random;
with Ada.Environment_Variables;
with Ada.Text_IO;
with Axl.Atoms;
with Axl.Auth;
with Axl.Connection;
with Axl.Errors;
with Axl.Events;
with Axl.Ext.Randr;
with Axl.Keyboard;
with Axl.Keysyms;
with Axl.Requests;
with Axl.Types;
with Axl.Wire;
with Test_Sink_Log;

procedure Test_Main is

   use type Axl.Wire.Byte_Array;
   use type Axl.Wire.U8;
   use type Axl.Wire.U16;
   use type Axl.Wire.U32;
   use type Axl.Wire.I16;
   use type Axl.Types.Window_Id;
   use type Axl.Types.XID;
   use type Axl.Types.Card16;
   use type Axl.Connection.Sequence_Number;
   use type Axl.Types.Atom;
   use type Axl.Types.Rect16;
   use type Axl.Types.Card32;
   use type Axl.Types.Event_Mask;
   use type Axl.Types.Keysym;
   use type Axl.Types.Int16;
   use type Axl.Types.Int32;
   use type Axl.Requests.Map_State;
   use type Axl.Requests.Grab_Status;
   use type Axl.Requests.Property_Format;

   package W renames Axl.Wire;

   Failures : Natural := 0;
   Passed   : Natural := 0;

   procedure Check (Name : String; OK : Boolean) is
   begin
      if OK then
         Passed := Passed + 1;
      else
         Ada.Text_IO.Put_Line ("FAIL " & Name);
         Failures := Failures + 1;
      end if;
   end Check;

   procedure Test_Wire is
      B : W.Buffer;
   begin
      W.Put_U8 (B, 16#AB#);
      W.Put_U16 (B, 16#1234#);
      W.Put_U32 (B, 16#DEADBEEF#);
      W.Put_I16 (B, -2);
      Check ("wire le bytes",
        W.Contents (B) = [16#AB#, 16#34#, 16#12#, 16#EF#, 16#BE#, 16#AD#, 16#DE#, 16#FE#, 16#FF#]);
      Check ("wire get u16", W.Get_U16 (W.Contents (B), 2) = 16#1234#);
      Check ("wire get u32", W.Get_U32 (W.Contents (B), 4) = 16#DEADBEEF#);
      Check ("wire get i16", W.Get_I16 (W.Contents (B), 8) = -2);
      Check ("wire get u16 be", W.Get_U16_BE ([16#01#, 16#00#], 1) = 256);
      W.Pad_To_4 (B);
      Check ("wire pad to 4", B.Length = 12);
      W.Clear (B);
      W.Put_String (B, "abcde");
      W.Pad_To_4 (B);
      Check ("wire padded string", W.Contents (B) = [97, 98, 99, 100, 101, 0, 0, 0]);
      Check ("pad size", W.Pad_Size (0) = 0 and then W.Pad_Size (1) = 3
        and then W.Pad_Size (4) = 0 and then W.Pad_Size (7) = 1);
      Check ("bytes roundtrip", W.To_String (W.To_Bytes ("hi")) = "hi");
   end Test_Wire;

   procedure Expect_Reject (S : String) is
      Raised : Boolean := False;
   begin
      declare
         D : constant Axl.Auth.Display_Info := Axl.Auth.Parse_Display (S);
         pragma Unreferenced (D);
      begin
         null;
      end;
   exception
      when Axl.Connection_Error =>
         Raised := True;
         Check ("display rejects " & S, Raised);
      when others =>
         Check ("display rejects " & S, False);
   end Expect_Reject;

   procedure Test_Display is
      use Axl.Auth;
   begin
      Check ("display :0", Parse_Display (":0") = (Display => 0, Screen => 0));
      Check ("display :1.2", Parse_Display (":1.2") = (Display => 1, Screen => 2));
      Check ("display unix:3", Parse_Display ("unix:3") = (Display => 3, Screen => 0));
      Check ("socket path", Socket_Path ((Display => 7, Screen => 0)) = "/tmp/.X11-unix/X7");

      Expect_Reject ("localhost:0");
      Expect_Reject ("0");
      Expect_Reject (":x");
      Expect_Reject (":");
      Expect_Reject (":1.");
   end Test_Display;

   function Field (S : String) return W.Byte_Array is
     ([W.U8 (S'Length / 256), W.U8 (S'Length mod 256)] & W.To_Bytes (S));

   function Entry_Of (Family : Natural; Host, Num, Name, Data : String) return W.Byte_Array is
     ([W.U8 (Family / 256), W.U8 (Family mod 256)]
      & Field (Host) & Field (Num) & Field (Name) & Field (Data));

   procedure Test_Xauthority is
      use Axl.Auth;
      Cookie_A : constant String := "AAAAAAAAAAAAAAAA";
      Cookie_B : constant String := "BBBBBBBBBBBBBBBB";
      File : constant W.Byte_Array :=
        Entry_Of (256, "otherhost", "0", Cookie_Name, Cookie_A)
        & Entry_Of (256, "myhost", "1", Cookie_Name, Cookie_A)
        & Entry_Of (256, "myhost", "0", "XDM-AUTHORIZATION-1", Cookie_A)
        & Entry_Of (256, "myhost", "0", Cookie_Name, Cookie_B);
   begin
      declare
         C : constant Credentials := Find_Cookie (File, "myhost", 0);
      begin
         Check ("xauth match", C.Has_Cookie and then C.Cookie = W.To_Bytes (Cookie_B));
      end;
      declare
         C : constant Credentials := Find_Cookie (File, "myhost", 1);
      begin
         Check ("xauth display", C.Has_Cookie and then C.Cookie = W.To_Bytes (Cookie_A));
      end;
      Check ("xauth no match", not Find_Cookie (File, "nohost", 0).Has_Cookie);
      Check ("xauth wildcard",
        Find_Cookie (Entry_Of (65_535, "", "", Cookie_Name, Cookie_A), "x", 5).Has_Cookie);
      Check ("xauth truncated",
        not Find_Cookie (File (1 .. File'Last - 3), "myhost", 0).Has_Cookie);
      Check ("xauth empty", not Find_Cookie ([], "myhost", 0).Has_Cookie);
   end Test_Xauthority;

   procedure Test_Keysyms is
      use Axl.Keysyms;
   begin
      Check ("keysym return", Value ("Return") = 16#FF0D#);
      Check ("keysym case sensitive", Value ("a") = 16#61# and then Value ("A") = 16#41#);
      Check ("keysym unknown", Value ("NoSuchKey") = No_Symbol);
      Check ("keysym name", Name (16#FF1B#) = "Escape");
      Check ("keysym first and last",
        Value ("0") = 16#30# and then Value ("zstroke") /= No_Symbol);
   end Test_Keysyms;

   type Test_Atom is (WM_Protocols, WM_Delete_Window, Net_WM_Name);

   function Test_Atom_Name (A : Test_Atom) return String is
     (case A is
         when WM_Protocols     => "WM_PROTOCOLS",
         when WM_Delete_Window => "WM_DELETE_WINDOW",
         when Net_WM_Name      => "_NET_WM_NAME");

   package Test_Atoms is new Axl.Atoms (Test_Atom, Test_Atom_Name);

   procedure Test_Live (Display : String; Threaded : Boolean) is
      use Axl.Types;
      use Axl.Events;
      package R renames Axl.Requests;

      C : Axl.Connection.Connection;

      function No_Errors return Boolean is
         M  : Axl.Connection.Message;
         OK : Boolean := True;
      begin
         C.Sync;
         while C.Poll_Event (M) loop
            if Decode (C, M).Kind = X_Error then
               OK := False;
            end if;
         end loop;
         return OK;
      end No_Errors;

      function Wait_For (K : Event_Kind; Win : Window_Id) return Boolean is
         M : Axl.Connection.Message;
      begin
         for I in 1 .. 50 loop
            C.Wait_Event (M);
            declare
               E : constant Event := Decode (C, M);
            begin
               if E.Kind = K and then E.Window = Win then
                  return True;
               end if;
            end;
         end loop;
         return False;
      end Wait_For;

   begin
      C.Open (Display, Threaded => Threaded);
      declare
         S    : constant Axl.Connection.Screen_Info := C.Default_Screen;
         A    : constant XID := C.New_Id;
         B    : constant XID := C.New_Id;
         Win  : constant Window_Id := Window_Id (C.New_Id);
      begin
         Check ("live root", S.Root /= No_Window);
         Check ("live size", S.Width_Px > 0 and then S.Height_Px > 0);
         Check ("live ids distinct", A /= B);
         C.Sync;
         Check ("live sync", C.Last_Sequence = 1 or else Threaded);

         declare
            K1 : constant R.Atom_Cookie := R.Intern_Atom (C, "WM_PROTOCOLS");
            K2 : constant R.Atom_Cookie := R.Intern_Atom (C, "WM_PROTOCOLS");
            K3 : constant R.Atom_Cookie :=
              R.Intern_Atom (C, "AXL_SURELY_NOT_EXISTING", Only_If_Exists => True);
            A1 : constant R.Atom_Results.Result := R.Reply (C, K1);
            A2 : constant R.Atom_Results.Result := R.Reply (C, K2);
            A3 : constant R.Atom_Results.Result := R.Reply (C, K3);
         begin
            Check ("intern atom", A1.Ok and then A1.Value /= No_Atom);
            Check ("intern atom stable", A2.Ok and then A1.Value = A2.Value);
            Check ("intern only if exists", A3.Ok and then A3.Value = No_Atom);
         end;

         R.Create_Window
           (C, Win, S.Root, (10, 20, 300, 200), Border => 1,
            Attrs => R.Window_Attributes.Set
              (R.Window_Attributes.Set
                 (R.Window_Attributes.Empty, R.Back_Pixel, S.White_Pixel),
               R.Event_Mask, Card32 (Structure_Notify_Mask or Exposure_Mask)));
         R.Map_Window (C, Win);
         Check ("map notify", Wait_For (Map_Notify, Win));
         Check ("expose", Wait_For (Expose, Win));

         declare
            G : constant R.Geometry_Results.Result := R.Reply (C, R.Get_Geometry (C, XID (Win)));
         begin
            Check ("geometry", G.Ok and then G.Value.Area = (10, 20, 300, 200)
              and then G.Value.Border_Width = 1 and then G.Value.Root = S.Root);
         end;

         R.Configure_Window
           (C, Win, R.Config_Values.Set (R.Config_Values.Empty, R.Width, 400));
         Check ("configure notify", Wait_For (Configure_Notify, Win));
         declare
            G : constant R.Geometry_Results.Result := R.Reply (C, R.Get_Geometry (C, XID (Win)));
         begin
            Check ("configured width", G.Ok and then G.Value.Area.Width = 400);
         end;

         R.Change_Property_String (C, Win, Atom_WM_Name, Atom_String, "axl test");
         declare
            P : constant R.Property_Results.Result :=
              R.Reply (C, R.Get_Property (C, Win, Atom_WM_Name));
         begin
            Check ("property roundtrip", P.Ok and then P.Value.Format = 8
              and then P.Value.Typ = Atom_String
              and then W.To_String (R.Value_Bytes (P.Value)) = "axl test");
         end;

         R.Change_Property (C, Win, Atom_WM_Class, Atom_Cardinal, 32, [1, 0, 0, 0, 2, 0, 0, 0]);
         declare
            P : constant R.Property_Results.Result :=
              R.Reply (C, R.Get_Property (C, Win, Atom_WM_Class));
         begin
            Check ("property 32", P.Ok and then P.Value.Format = 32
              and then R.Value_32 (P.Value, 2) = 2);
         end;

         declare
            T : constant R.Tree_Results.Result := R.Reply (C, R.Query_Tree (C, S.Root));
         begin
            Check ("query tree", T.Ok and then T.Value.Children.Contains (Win));
         end;

         declare
            G : constant R.Geometry_Results.Result :=
              R.Reply (C, R.Get_Geometry (C, 16#7FFF_FF00#));
         begin
            Check ("error in reply", not G.Ok and then G.Error.Code = 9
              and then G.Error.Major = 14);
         end;

         R.Map_Window (C, 16#7FFF_FF00#);
         C.Sync;
         declare
            M     : Axl.Connection.Message;
            Found : Boolean := False;
         begin
            while C.Poll_Event (M) loop
               declare
                  E : constant Event := Decode (C, M);
               begin
                  if E.Kind = X_Error then
                     Found := E.Error.Code = Axl.Errors.Bad_Window
                       and then Axl.Errors.Describe (C, E.Error)
                                  = "BadWindow in MapWindow(0x7fffff00)";
                  end if;
               end;
            end loop;
            Check ("unsolicited error queued", Found);
         end;

         declare
            K     : Axl.Keyboard.Keyboard_Map;
         begin
            Axl.Keyboard.Load (C, K);
            declare
               Codes : constant Axl.Keyboard.Keycode_Vectors.Vector :=
                 Axl.Keyboard.Keycodes_Of (K, Axl.Keysyms.XK_Return);
            begin
               Check ("keycode for return", not Codes.Is_Empty
                 and then Axl.Keyboard.Keysym_Of (K, Codes.First_Element) = Axl.Keysyms.XK_Return);
            end;
            Check ("num lock modifier", Axl.Keyboard.Num_Lock_Mask (K) /= 0);
         end;

         declare
            T : Test_Atoms.Atom_Table;
            Before : constant Axl.Connection.Sequence_Number := C.Last_Sequence;
         begin
            Test_Atoms.Intern (C, T);
            Check ("atom batch", C.Last_Sequence = Before + 3
              and then (for all A of T => A /= No_Atom));
            Check ("atom name", R.Reply (C, R.Get_Atom_Name (C, T (Net_WM_Name))) = "_NET_WM_NAME");

            R.Set_Selection_Owner (C, Win, T (WM_Protocols));
            declare
               O : constant R.Window_Results.Result :=
                 R.Reply (C, R.Get_Selection_Owner (C, T (WM_Protocols)));
            begin
               Check ("selection owner", O.Ok and then O.Value = Win);
            end;
         end;

         declare
            A : constant R.Window_Attributes_Results.Result :=
              R.Reply (C, R.Get_Window_Attributes (C, Win));
         begin
            Check ("window attributes", A.Ok and then A.Value.Map = R.Viewable
              and then not A.Value.Override_Redirect
              and then A.Value.Your_Event_Mask = (Structure_Notify_Mask or Exposure_Mask));
         end;

         R.Warp_Pointer (C, Win, 5, 7);
         declare
            P : constant R.Pointer_Results.Result := R.Reply (C, R.Query_Pointer (C, Win));
         begin
            Check ("warp and query pointer", P.Ok and then P.Value.Win_X = 5
              and then P.Value.Win_Y = 7 and then P.Value.Root = S.Root);
         end;

         declare
            G : constant R.Grab_Results.Result :=
              R.Reply (C, R.Grab_Pointer (C, Win, Button_Press_Mask));
         begin
            Check ("grab pointer", G.Ok and then G.Value = R.Success);
            R.Ungrab_Pointer (C);
         end;

         declare
            Font : constant Font_Id := Font_Id (C.New_Id);
            GC   : constant GContext_Id := GContext_Id (C.New_Id);
            Pix  : constant Pixmap_Id := Pixmap_Id (C.New_Id);
            Cur  : constant Cursor_Id := Cursor_Id (C.New_Id);
         begin
            R.Open_Font (C, Font, "fixed");
            declare
               F : constant R.Font_Results.Result := R.Reply (C, R.Query_Font (C, Font));
               E : constant R.Extents_Results.Result :=
                 R.Reply (C, R.Query_Text_Extents (C, Font, "hello"));
            begin
               Check ("query font", F.Ok and then F.Value.Ascent > 0
                 and then F.Value.Max_Char_Width > 0);
               Check ("text extents", E.Ok
                 and then E.Value.Overall_Width = 5 * Int32 (F.Value.Max_Char_Width));
            end;

            R.Create_GC (C, GC, XID (Win), R.GC_Values.Set
              (R.GC_Values.Set (R.GC_Values.Empty, R.Foreground, S.Black_Pixel),
               R.Font, Card32 (Font)));
            R.Create_Pixmap (C, Pix, XID (Win), 50, 20, S.Root_Depth);
            R.Poly_Fill_Rectangle (C, XID (Pix), GC, [(0, 0, 50, 20)]);
            R.Copy_Area (C, XID (Pix), XID (Win), GC, 0, 0, 10, 10, 50, 20);
            R.Image_Text_8 (C, XID (Win), GC, 10, 50, "axl");
            R.Image_Text_16 (C, XID (Win), GC, 10, 70, "axl16");
            R.Clear_Area (C, Win, (0, 0, 10, 10));
            R.Create_Glyph_Cursor (C, Cur, Font, 68);
            R.Change_Window_Attributes
              (C, Win, R.Window_Attributes.Set (R.Window_Attributes.Empty, R.Cursor, Card32 (Cur)));
            R.Free_Pixmap (C, Pix);
            R.Free_GC (C, GC);
            R.Close_Font (C, Font);
            Check ("drawing without errors", No_Errors);
         end;

         declare
            Col : constant R.Color_Results.Result :=
              R.Reply (C, R.Alloc_Color (C, S.Default_Colormap, 16#FFFF#, 0, 0));
         begin
            Check ("alloc color", Col.Ok and then Col.Value.Red = 16#FFFF#);
         end;

         declare
            RR : Axl.Ext.Randr.Randr_State;
         begin
            Axl.Ext.Randr.Init (C, RR);
            Check ("randr present", Axl.Ext.Randr.Has_Monitors (RR));
            if Axl.Ext.Randr.Has_Monitors (RR) then
               declare
                  Mons : constant Axl.Ext.Randr.Monitor_Vectors.Vector :=
                    Axl.Ext.Randr.Get_Monitors (C, RR, S.Root);
               begin
                  Check ("randr monitors", not Mons.Is_Empty
                    and then Mons.First_Element.Area.Width = S.Width_Px);
               end;
               Axl.Ext.Randr.Select_Input
                 (C, RR, S.Root, Axl.Ext.Randr.Screen_Change_Notify_Mask);
               Check ("randr select input", No_Errors);
            end if;
         end;

         declare
            Before : Natural;
         begin
            C.Flush;
            Before := C.Write_Count;
            for I in 1 .. 100 loop
               R.Map_Window (C, Win);
            end loop;
            C.Flush;
            Check ("batched writes", C.Write_Count = Before + 1);
         end;

         R.Destroy_Window (C, Win);
         Check ("destroy notify", Wait_For (Destroy_Notify, Win));
      end;
      C.Close;
   end Test_Live;

   procedure Fuzz_Decoder is
      package Random_Bytes is new Ada.Numerics.Discrete_Random (Axl.Wire.U8);
      Gen     : Random_Bytes.Generator;
      C       : Axl.Connection.Connection;
      M       : Axl.Connection.Message;
      Crashes : Natural := 0;
   begin
      Random_Bytes.Reset (Gen, 42);
      for I in 1 .. 200_000 loop
         for B of M loop
            B := Random_Bytes.Random (Gen);
         end loop;
         M (1) := Axl.Wire.U8 (I mod 256);
         begin
            declare
               E : constant Axl.Events.Event := Axl.Events.Decode (C, M);
               pragma Unreferenced (E);
            begin
               null;
            end;
         exception
            when Axl.Protocol_Error =>
               null;
            when others =>
               Crashes := Crashes + 1;
         end;
      end loop;
      Check ("fuzz event decoder", Crashes = 0);
   end Fuzz_Decoder;

   procedure Test_Sink (Display : String) is
      use Axl.Types;
      package R renames Axl.Requests;
      C   : Axl.Connection.Connection;
      Win : Window_Id;
      Map_Notify_Code : constant := 19;
      X_Error_Code    : constant := 0;
   begin
      C.Open (Display, Threaded => True, Sink => Test_Sink_Log.Put'Access);
      Win := Window_Id (C.New_Id);
      R.Create_Window
        (C, Win, C.Default_Screen.Root, (0, 0, 50, 50),
         Attrs => R.Window_Attributes.Set
           (R.Window_Attributes.Empty, R.Event_Mask, Card32 (Structure_Notify_Mask)));
      R.Map_Window (C, Win);
      R.Map_Window (C, 16#7FFF_FF00#);
      C.Sync;
      Check ("sink got map notify", Test_Sink_Log.Count_Code (Map_Notify_Code) = 1);
      Check ("sink got error", Test_Sink_Log.Count_Code (X_Error_Code) = 1);
      declare
         G : constant R.Geometry_Results.Result := R.Reply (C, R.Get_Geometry (C, XID (Win)));
      begin
         Check ("threaded reply with sink", G.Ok and then G.Value.Area.Width = 50);
      end;
      C.Close;
      Check ("closed", not C.Is_Open);
   end Test_Sink;

begin
   Test_Wire;
   Test_Display;
   Test_Xauthority;
   Test_Keysyms;
   Fuzz_Decoder;

   if Ada.Environment_Variables.Exists ("AXL_TEST_DISPLAY") then
      Test_Live (Ada.Environment_Variables.Value ("AXL_TEST_DISPLAY"), Threaded => False);
      Test_Live (Ada.Environment_Variables.Value ("AXL_TEST_DISPLAY"), Threaded => True);
      Test_Sink (Ada.Environment_Variables.Value ("AXL_TEST_DISPLAY"));
   end if;

   Ada.Text_IO.Put_Line
     (Natural'Image (Passed) & " passed," & Natural'Image (Failures) & " failed");
   if Failures > 0 then
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
   end if;
end Test_Main;
