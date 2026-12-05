package body Test_Sink_Log is

   use type Axl.Wire.U8;

   type Code_Counts is array (Axl.Wire.U8) of Natural;

   protected Log is
      procedure Put (M : Axl.Connection.Message);
      function Count_Code (Code : Axl.Wire.U8) return Natural;
   private
      Codes : Code_Counts := [others => 0];
   end Log;

   protected body Log is
      procedure Put (M : Axl.Connection.Message) is
      begin
         Codes (M (1) and 16#7F#) := Codes (M (1) and 16#7F#) + 1;
      end Put;

      function Count_Code (Code : Axl.Wire.U8) return Natural is (Codes (Code));
   end Log;

   procedure Put (M : Axl.Connection.Message) is
   begin
      Log.Put (M);
   end Put;

   function Count_Code (Code : Axl.Wire.U8) return Natural is (Log.Count_Code (Code));

end Test_Sink_Log;
