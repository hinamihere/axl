with Ada.Containers.Vectors;
with Axl.Connection;
with Axl.Types;
with Axl.Wire;

package Axl.Keyboard is

   use Axl.Types;
   use type Wire.U16;

   subtype Modifier_Mask is Wire.U16;

   Shift_Mask   : constant Modifier_Mask := 2**0;
   Lock_Mask    : constant Modifier_Mask := 2**1;
   Control_Mask : constant Modifier_Mask := 2**2;
   Mod1_Mask    : constant Modifier_Mask := 2**3;
   Mod2_Mask    : constant Modifier_Mask := 2**4;
   Mod3_Mask    : constant Modifier_Mask := 2**5;
   Mod4_Mask    : constant Modifier_Mask := 2**6;
   Mod5_Mask    : constant Modifier_Mask := 2**7;
   Any_Modifier : constant Modifier_Mask := 2**15;

   package Keycode_Vectors is new Ada.Containers.Vectors (Positive, Keycode);

   type Keyboard_Map is private;

   procedure Load (C : in out Axl.Connection.Connection; K : out Keyboard_Map);

   function Keysym_Of (K : Keyboard_Map; Code : Keycode; Column : Natural := 0) return Keysym;

   function Keycodes_Of (K : Keyboard_Map; Sym : Keysym) return Keycode_Vectors.Vector;

   function Modifier_Of (K : Keyboard_Map; Sym : Keysym) return Modifier_Mask;

   function Num_Lock_Mask (K : Keyboard_Map) return Modifier_Mask;

private

   Max_Columns : constant := 8;

   type Column_Array is array (0 .. Max_Columns - 1) of Keysym;
   type Keysym_Table is array (Keycode) of Column_Array;

   type Modifier_Index is range 0 .. 7;
   type Modifier_Table is array (Modifier_Index) of Keycode_Vectors.Vector;

   type Keyboard_Map is record
      Syms      : Keysym_Table := [others => [others => 0]];
      Modifiers : Modifier_Table;
   end record;

end Axl.Keyboard;
