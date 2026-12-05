package body Axl.Value_Lists is

   use type Wire.U32;

   function Set (L : Value_List; K : Key; V : Types.Card32) return Value_List is
      R : Value_List := L;
   begin
      R.Present (K) := True;
      R.Value (K) := V;
      return R;
   end Set;

   function Mask (L : Value_List) return Wire.U32 is
      M : Wire.U32 := 0;
   begin
      for K in Key loop
         if L.Present (K) then
            M := M or 2**(Key'Pos (K) - Key'Pos (Key'First));
         end if;
      end loop;
      return M;
   end Mask;

   function Count (L : Value_List) return Natural is
      N : Natural := 0;
   begin
      for K in Key loop
         if L.Present (K) then
            N := N + 1;
         end if;
      end loop;
      return N;
   end Count;

   procedure Put_Values (B : in out Wire.Buffer; L : Value_List) is
   begin
      for K in Key loop
         if L.Present (K) then
            Wire.Put_U32 (B, Wire.U32 (L.Value (K)));
         end if;
      end loop;
   end Put_Values;

end Axl.Value_Lists;
