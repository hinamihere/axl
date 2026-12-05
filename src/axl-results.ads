with Axl.Connection;

generic
   type Value_Type is private;
package Axl.Results is

   type Result (Ok : Boolean := False) is record
      case Ok is
         when True  => Value : Value_Type;
         when False => Error : Connection.Error_Info;
      end case;
   end record;

end Axl.Results;
