with Axl.Types;
with Axl.Wire;

generic
   type Key is (<>);
package Axl.Value_Lists is

   type Value_List is private;

   Empty : constant Value_List;

   function Set (L : Value_List; K : Key; V : Types.Card32) return Value_List;

   function Mask (L : Value_List) return Wire.U32;

   function Count (L : Value_List) return Natural;

   procedure Put_Values (B : in out Wire.Buffer; L : Value_List)
   with Pre => 4 * Count (L) <= Wire.Room (B);

private

   type Flags is array (Key) of Boolean;
   type Values is array (Key) of Types.Card32;

   type Value_List is record
      Present : Flags := [others => False];
      Value   : Values := [others => 0];
   end record;

   Empty : constant Value_List := (Present => [others => False], Value => [others => 0]);

end Axl.Value_Lists;
