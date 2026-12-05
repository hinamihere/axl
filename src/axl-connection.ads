with Interfaces;
with Axl.Types;
with Axl.Wire;
private with Ada.Containers.Doubly_Linked_Lists;
private with Ada.Containers.Indefinite_Ordered_Maps;
private with Ada.Containers.Ordered_Sets;
private with GNAT.Sockets;

package Axl.Connection is

   use Axl.Types;

   type Sequence_Number is new Interfaces.Unsigned_64;

   Max_Screens : constant := 8;

   type Screen_Info is record
      Root             : Window_Id := No_Window;
      Default_Colormap : Colormap_Id := 0;
      White_Pixel      : Card32 := 0;
      Black_Pixel      : Card32 := 0;
      Width_Px         : Card16 := 0;
      Height_Px        : Card16 := 0;
      Width_Mm         : Card16 := 0;
      Height_Mm        : Card16 := 0;
      Root_Visual      : Visual_Id := 0;
      Root_Depth       : Wire.U8 := 0;
   end record;

   type Screen_Array is array (1 .. Max_Screens) of Screen_Info;

   type Setup_Info is record
      Release            : Card32 := 0;
      Resource_Id_Base   : Card32 := 0;
      Resource_Id_Mask   : Card32 := 0;
      Max_Request_Length : Natural := 0;
      Min_Keycode        : Keycode := Keycode'First;
      Max_Keycode        : Keycode := Keycode'Last;
      Screen_Count       : Natural := 0;
      Screens            : Screen_Array;
   end record;

   subtype Message is Wire.Byte_Array (1 .. 32);

   type Error_Info is record
      Code      : Wire.U8 := 0;
      Sequence  : Sequence_Number := 0;
      Bad_Value : Card32 := 0;
      Minor     : Wire.U16 := 0;
      Major     : Wire.U8 := 0;
   end record;

   function To_Error (M : Message; Sequence : Sequence_Number) return Error_Info;

   type Reply_Result (Ok : Boolean; Length : Natural) is record
      case Ok is
         when True  => Data : Wire.Byte_Array (1 .. Length);
         when False => Error : Error_Info;
      end case;
   end record;

   type Connection is tagged limited private;

   procedure Open (C : in out Connection; Display_Name : String := "");

   procedure Close (C : in out Connection);

   function Is_Open (C : Connection) return Boolean;

   function Setup (C : Connection) return Setup_Info;

   function Screen_Number (C : Connection) return Positive;

   function Default_Screen (C : Connection) return Screen_Info;

   function New_Id (C : in out Connection) return XID;

   function Send
     (C : in out Connection; Request : Wire.Byte_Array; Has_Reply : Boolean)
      return Sequence_Number
   with Pre => Request'Length >= 4 and then Request'Length mod 4 = 0;

   procedure Send (C : in out Connection; Request : Wire.Byte_Array)
   with Pre => Request'Length >= 4 and then Request'Length mod 4 = 0;

   procedure Flush (C : in out Connection);

   function Wait_Reply (C : in out Connection; Seq : Sequence_Number) return Reply_Result;

   procedure Wait_Event (C : in out Connection; M : out Message);

   function Poll_Event (C : in out Connection; M : out Message) return Boolean;

   function Last_Sequence (C : Connection) return Sequence_Number;

   function Widen (C : Connection; Short : Wire.U16) return Sequence_Number;

   function Request_Opcode (C : Connection; Seq : Sequence_Number) return Wire.U8;

   procedure Sync (C : in out Connection);

   function Socket_Fd (C : Connection) return Integer;

private

   use type Wire.U8;

   package Message_Queues is new Ada.Containers.Doubly_Linked_Lists (Message, Wire."=");

   package Reply_Maps is new Ada.Containers.Indefinite_Ordered_Maps
     (Sequence_Number, Reply_Result);

   package Sequence_Sets is new Ada.Containers.Ordered_Sets (Sequence_Number);

   Ring_Size : constant := 256;

   type Ring_Entry is record
      Seq    : Sequence_Number := 0;
      Opcode : Wire.U8 := 0;
   end record;

   type Request_Ring is array (0 .. Ring_Size - 1) of Ring_Entry;

   type Connection is tagged limited record
      Socket   : GNAT.Sockets.Socket_Type := GNAT.Sockets.No_Socket;
      Open     : Boolean := False;
      Info     : Setup_Info;
      Screen   : Positive := 1;
      Out_Buf  : Wire.Buffer;
      Next_Id  : Card32 := 0;
      Sent     : Sequence_Number := 0;
      Events   : Message_Queues.List;
      Replies  : Reply_Maps.Map;
      Pending  : Sequence_Sets.Set;
      Recent   : Request_Ring;
   end record;

end Axl.Connection;
