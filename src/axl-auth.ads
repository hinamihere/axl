with Axl.Wire;

package Axl.Auth is

   type Display_Info is record
      Display : Natural := 0;
      Screen  : Natural := 0;
   end record;

   function Parse_Display (S : String) return Display_Info;

   function Socket_Path (D : Display_Info) return String;

   Cookie_Name : constant String := "MIT-MAGIC-COOKIE-1";

   type Credentials (Has_Cookie : Boolean := False) is record
      case Has_Cookie is
         when True  => Cookie : Wire.Byte_Array (1 .. 16);
         when False => null;
      end case;
   end record;

   function Find_Cookie
     (Data : Wire.Byte_Array; Hostname : String; Display : Natural) return Credentials;

   function Load (Display : Natural) return Credentials;

end Axl.Auth;
