with Ada.Containers.Vectors;
with Axl.Connection;
with Axl.Events;
with Axl.Requests;
with Axl.Types;
with Axl.Wire;

package Axl.Ext.Randr is

   use Axl.Types;

   type Randr_State is record
      Extension : Requests.Extension_Info;
      Major     : Natural := 0;
      Minor     : Natural := 0;
   end record;

   procedure Init (C : in out Axl.Connection.Connection; R : out Randr_State);

   function Has_Monitors (R : Randr_State) return Boolean is
     (R.Extension.Present and then (R.Major > 1 or else (R.Major = 1 and then R.Minor >= 5)));

   type Monitor_Info is record
      Name      : Atom := No_Atom;
      Primary   : Boolean := False;
      Automatic : Boolean := False;
      Area      : Rect16;
      Width_Mm  : Card32 := 0;
      Height_Mm : Card32 := 0;
   end record;

   package Monitor_Vectors is new Ada.Containers.Vectors (Positive, Monitor_Info);

   function Get_Monitors
     (C : in out Axl.Connection.Connection; R : Randr_State; Root : Window_Id)
      return Monitor_Vectors.Vector
   with Pre => Has_Monitors (R);

   Screen_Change_Notify_Mask : constant Wire.U16 := 1;
   Crtc_Change_Notify_Mask   : constant Wire.U16 := 2;
   Output_Change_Notify_Mask : constant Wire.U16 := 4;

   procedure Select_Input
     (C : in out Axl.Connection.Connection; R : Randr_State; W : Window_Id; Mask : Wire.U16)
   with Pre => R.Extension.Present;

   function Is_Screen_Change (R : Randr_State; E : Events.Event) return Boolean;

   function Is_Notify (R : Randr_State; E : Events.Event) return Boolean;

end Axl.Ext.Randr;
