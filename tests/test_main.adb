with Ada.Command_Line;
with Ada.Environment_Variables;
with Ada.Text_IO;
with Axl.Auth;
with Axl.Connection;
with Axl.Types;
with Axl.Wire;

procedure Test_Main is

   use type Axl.Wire.Byte_Array;
   use type Axl.Wire.U16;
   use type Axl.Wire.U32;
   use type Axl.Wire.I16;
   use type Axl.Types.Window_Id;
   use type Axl.Types.XID;
   use type Axl.Types.Card16;
   use type Axl.Connection.Sequence_Number;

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

   procedure Test_Live (Display : String) is
      C : Axl.Connection.Connection;
   begin
      C.Open (Display);
      declare
         S : constant Axl.Connection.Screen_Info := C.Default_Screen;
         A : constant Axl.Types.XID := C.New_Id;
         B : constant Axl.Types.XID := C.New_Id;
      begin
         Check ("live root", S.Root /= Axl.Types.No_Window);
         Check ("live size", S.Width_Px > 0 and then S.Height_Px > 0);
         Check ("live ids distinct", A /= B);
         C.Sync;
         Check ("live sync", C.Last_Sequence = 1);
      end;
      C.Close;
   end Test_Live;

begin
   Test_Wire;
   Test_Display;
   Test_Xauthority;

   if Ada.Environment_Variables.Exists ("AXL_TEST_DISPLAY") then
      Test_Live (Ada.Environment_Variables.Value ("AXL_TEST_DISPLAY"));
   end if;

   Ada.Text_IO.Put_Line
     (Natural'Image (Passed) & " passed," & Natural'Image (Failures) & " failed");
   if Failures > 0 then
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
   end if;
end Test_Main;
