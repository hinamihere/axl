with Axl.Keysyms;

package body Axl.Keyboard is

   function Keysym_Of (K : Keyboard_Map; Code : Keycode; Column : Natural := 0) return Keysym is
     (if Column < Max_Columns then K.Syms (Code) (Column) else 0);

   function Keycodes_Of (K : Keyboard_Map; Sym : Keysym) return Keycode_Vectors.Vector is
      R : Keycode_Vectors.Vector;
   begin
      for Code in Keycode loop
         if (for some S of K.Syms (Code) => S = Sym) and then not R.Contains (Code) then
            R.Append (Code);
         end if;
      end loop;
      return R;
   end Keycodes_Of;

   function Modifier_Of (K : Keyboard_Map; Sym : Keysym) return Modifier_Mask is
      Codes : constant Keycode_Vectors.Vector := Keycodes_Of (K, Sym);
   begin
      for M in Modifier_Index loop
         for Code of K.Modifiers (M) loop
            if Codes.Contains (Code) then
               return 2**Natural (M);
            end if;
         end loop;
      end loop;
      return 0;
   end Modifier_Of;

   function Num_Lock_Mask (K : Keyboard_Map) return Modifier_Mask is
     (Modifier_Of (K, Keysyms.XK_Num_Lock));

   procedure Load (C : in out Axl.Connection.Connection; K : out Keyboard_Map) is
      First : constant Keycode := C.Setup.Min_Keycode;
      Count : constant Natural := Natural (C.Setup.Max_Keycode) - Natural (First) + 1;
      Map_Seq : constant Axl.Connection.Sequence_Number :=
        C.Send ([101, 0, 2, 0, Wire.U8 (First), Wire.U8 (Count), 0, 0], Has_Reply => True);
      Mod_Seq : constant Axl.Connection.Sequence_Number :=
        C.Send ([119, 0, 1, 0], Has_Reply => True);
   begin
      K := (Syms => [others => [others => 0]], Modifiers => [others => <>]);

      declare
         R : constant Axl.Connection.Reply_Result := C.Wait_Reply (Map_Seq);
      begin
         if not R.Ok then
            raise Protocol_Error with "GetKeyboardMapping failed";
         end if;
         declare
            Per : constant Natural := Natural (R.Data (2));
         begin
            for I in 0 .. Count - 1 loop
               for Col in 0 .. Natural'Min (Per, Max_Columns) - 1 loop
                  K.Syms (Keycode (Natural (First) + I)) (Col) :=
                    Keysym (Wire.Get_U32 (R.Data, 33 + 4 * (I * Per + Col)));
               end loop;
            end loop;
         end;
      end;

      declare
         R : constant Axl.Connection.Reply_Result := C.Wait_Reply (Mod_Seq);
      begin
         if not R.Ok then
            raise Protocol_Error with "GetModifierMapping failed";
         end if;
         declare
            Per : constant Natural := Natural (R.Data (2));
         begin
            for M in Modifier_Index loop
               for I in 0 .. Per - 1 loop
                  declare
                     Code : constant Wire.U8 := R.Data (33 + Natural (M) * Per + I);
                  begin
                     if Natural (Code) >= Natural (Keycode'First) then
                        K.Modifiers (M).Append (Keycode (Code));
                     end if;
                  end;
               end loop;
            end loop;
         end;
      end;
   end Load;

end Axl.Keyboard;
