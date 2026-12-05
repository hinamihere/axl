with Ada.Directories;
with Ada.Environment_Variables;
with Ada.Streams.Stream_IO;
with GNAT.Sockets;

package body Axl.Auth is

   Family_Local : constant := 256;
   Family_Wild  : constant := 65_535;

   function Parse_Display (S : String) return Display_Info is
      Colon : Natural := 0;
      Dot   : Natural := 0;
      R     : Display_Info;
   begin
      for I in reverse S'Range loop
         if S (I) = ':' then
            Colon := I;
            exit;
         end if;
      end loop;

      if Colon = 0 then
         raise Connection_Error with "invalid DISPLAY """ & S & """";
      end if;

      declare
         Host : constant String := S (S'First .. Colon - 1);
      begin
         if Host /= "" and then Host /= "unix" then
            raise Connection_Error with "TCP displays are not supported: """ & S & """";
         end if;
      end;

      for I in Colon + 1 .. S'Last loop
         if S (I) = '.' then
            Dot := I;
            exit;
         end if;
      end loop;

      begin
         if Dot = 0 then
            R.Display := Natural'Value (S (Colon + 1 .. S'Last));
         else
            R.Display := Natural'Value (S (Colon + 1 .. Dot - 1));
            R.Screen := Natural'Value (S (Dot + 1 .. S'Last));
         end if;
      exception
         when Constraint_Error =>
            raise Connection_Error with "invalid DISPLAY """ & S & """";
      end;
      return R;
   end Parse_Display;

   function Image (N : Natural) return String is
      S : constant String := Natural'Image (N);
   begin
      return S (S'First + 1 .. S'Last);
   end Image;

   function Socket_Path (D : Display_Info) return String is
     ("/tmp/.X11-unix/X" & Image (D.Display));

   function Find_Cookie
     (Data : Wire.Byte_Array; Hostname : String; Display : Natural) return Credentials
   is
      Pos : Positive := Data'First;

      function Field return String is
         Len : Natural;
      begin
         if not Wire.Has (Data, Pos, 2) then
            raise Protocol_Error with "truncated Xauthority";
         end if;
         Len := Natural (Wire.Get_U16_BE (Data, Pos));
         Pos := Pos + 2;
         if Len = 0 then
            return "";
         end if;
         if not Wire.Has (Data, Pos, Len) then
            raise Protocol_Error with "truncated Xauthority";
         end if;
         Pos := Pos + Len;
         return Wire.To_String (Data (Pos - Len .. Pos - 1));
      end Field;

   begin
      while Wire.Has (Data, Pos, 2) loop
         declare
            Family : constant Natural := Natural (Wire.Get_U16_BE (Data, Pos));
         begin
            Pos := Pos + 2;
            declare
               Address : constant String := Field;
               Number  : constant String := Field;
               Name    : constant String := Field;
               Cookie  : constant String := Field;
            begin
               if (Family = Family_Wild
                   or else (Family = Family_Local and then Address = Hostname))
                 and then (Number = "" or else Number = Image (Display))
                 and then Name = Cookie_Name
                 and then Cookie'Length = 16
               then
                  return (Has_Cookie => True, Cookie => Wire.To_Bytes (Cookie));
               end if;
            end;
         end;
      end loop;
      return (Has_Cookie => False);
   exception
      when Protocol_Error =>
         return (Has_Cookie => False);
   end Find_Cookie;

   function Read_File (Path : String) return Wire.Byte_Array is
      use Ada.Streams.Stream_IO;
      File : File_Type;
      Size : constant Natural := Natural (Ada.Directories.Size (Path));
      Raw  : Ada.Streams.Stream_Element_Array (1 .. Ada.Streams.Stream_Element_Offset (Size));
      Last : Ada.Streams.Stream_Element_Offset;
      R    : Wire.Byte_Array (1 .. Size);
   begin
      Open (File, In_File, Path);
      Read (File, Raw, Last);
      Close (File);
      for I in R'Range loop
         R (I) := Wire.U8 (Raw (Ada.Streams.Stream_Element_Offset (I)));
      end loop;
      return R (1 .. Natural (Last));
   end Read_File;

   function Authority_Path return String is
      package Env renames Ada.Environment_Variables;
   begin
      if Env.Exists ("XAUTHORITY") and then Env.Value ("XAUTHORITY") /= "" then
         return Env.Value ("XAUTHORITY");
      elsif Env.Exists ("HOME") then
         return Env.Value ("HOME") & "/.Xauthority";
      else
         return "";
      end if;
   end Authority_Path;

   function Load (Display : Natural) return Credentials is
      Path : constant String := Authority_Path;
   begin
      if Path = "" or else not Ada.Directories.Exists (Path) then
         return (Has_Cookie => False);
      end if;
      return Find_Cookie (Read_File (Path), GNAT.Sockets.Host_Name, Display);
   exception
      when Ada.Streams.Stream_IO.Use_Error | Ada.Streams.Stream_IO.Name_Error
         | Ada.Directories.Use_Error | Ada.Directories.Name_Error =>
         return (Has_Cookie => False);
   end Load;

end Axl.Auth;
