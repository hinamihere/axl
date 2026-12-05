with Axl.Connection;
with Axl.Types;

generic
   type Name is (<>);
   with function Atom_Name (N : Name) return String;
package Axl.Atoms is

   type Atom_Table is array (Name) of Types.Atom;

   procedure Intern (C : in out Axl.Connection.Connection; T : out Atom_Table);

end Axl.Atoms;
