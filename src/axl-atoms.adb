with Axl.Requests;

package body Axl.Atoms is

   procedure Intern (C : in out Axl.Connection.Connection; T : out Atom_Table) is
      Cookies : array (Name) of Requests.Atom_Cookie;
   begin
      for N in Name loop
         Cookies (N) := Requests.Intern_Atom (C, Atom_Name (N));
      end loop;
      for N in Name loop
         declare
            R : constant Requests.Atom_Results.Result := Requests.Reply (C, Cookies (N));
         begin
            if not R.Ok then
               raise Protocol_Error with "InternAtom failed for " & Atom_Name (N);
            end if;
            T (N) := R.Value;
         end;
      end loop;
   end Intern;

end Axl.Atoms;
