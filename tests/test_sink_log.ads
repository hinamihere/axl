with Axl.Connection;
with Axl.Wire;

package Test_Sink_Log is

   procedure Put (M : Axl.Connection.Message);

   function Count_Code (Code : Axl.Wire.U8) return Natural;

end Test_Sink_Log;
