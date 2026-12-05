with Ada.Text_IO;
with Axl.Atoms;
with Axl.Connection;
with Axl.Events;
with Axl.Keyboard;
with Axl.Keysyms;
with Axl.Requests;
with Axl.Types;

procedure Axl_Demo is

   use Axl.Types;
   use Axl.Events;

   package R renames Axl.Requests;

   type Demo_Atom is (WM_Protocols, WM_Delete_Window);

   function Demo_Atom_Name (A : Demo_Atom) return String is
     (case A is
         when WM_Protocols     => "WM_PROTOCOLS",
         when WM_Delete_Window => "WM_DELETE_WINDOW");

   package Demo_Atoms is new Axl.Atoms (Demo_Atom, Demo_Atom_Name);

   C     : Axl.Connection.Connection;
   Atoms : Demo_Atoms.Atom_Table;
   Keys  : Axl.Keyboard.Keyboard_Map;

   procedure Draw (Win : Window_Id; GC : GContext_Id) is
   begin
      R.Poly_Fill_Rectangle (C, XID (Win), GC, [(20, 20, 120, 60)]);
      R.Image_Text_8 (C, XID (Win), GC, 20, 110, "axl " & Axl.Version & ": press keys, Esc quits");
   end Draw;

begin
   C.Open;
   Demo_Atoms.Intern (C, Atoms);
   Axl.Keyboard.Load (C, Keys);

   declare
      S    : constant Axl.Connection.Screen_Info := C.Default_Screen;
      Win  : constant Window_Id := Window_Id (C.New_Id);
      Font : constant Font_Id := Font_Id (C.New_Id);
      GC   : constant GContext_Id := GContext_Id (C.New_Id);
      M    : Axl.Connection.Message;
   begin
      R.Create_Window
        (C, Win, S.Root, (0, 0, 400, 140),
         Attrs => R.Window_Attributes.Set
           (R.Window_Attributes.Set (R.Window_Attributes.Empty, R.Back_Pixel, S.White_Pixel),
            R.Event_Mask, Card32 (Exposure_Mask or Key_Press_Mask)));
      R.Change_Property_String (C, Win, Atom_WM_Name, Atom_String, "axl demo");
      R.Change_Property_32
        (C, Win, Atoms (WM_Protocols), Atom_Atom, [Card32 (Atoms (WM_Delete_Window))]);
      R.Open_Font (C, Font, "fixed");
      R.Create_GC (C, GC, XID (Win), R.GC_Values.Set
        (R.GC_Values.Set
           (R.GC_Values.Set (R.GC_Values.Empty, R.Foreground, S.Black_Pixel),
            R.Background, S.White_Pixel),
         R.Font, Card32 (Font)));
      R.Map_Window (C, Win);

      loop
         C.Wait_Event (M);
         declare
            E : constant Event := Decode (C, M);
         begin
            case E.Kind is
               when Expose =>
                  if E.Count = 0 then
                     Draw (Win, GC);
                  end if;
               when Key_Press =>
                  declare
                     Sym : constant Keysym :=
                       Axl.Keyboard.Keysym_Of (Keys, Keycode (E.Detail));
                  begin
                     Ada.Text_IO.Put_Line ("key " & Axl.Keysyms.Name (Sym));
                     exit when Sym = Axl.Keysyms.XK_Escape;
                  end;
               when Client_Message =>
                  exit when E.Message_Type = Atoms (WM_Protocols)
                    and then Atom (Data32 (E, 1)) = Atoms (WM_Delete_Window);
               when X_Error =>
                  Ada.Text_IO.Put_Line ("X error" & E.Error.Code'Image);
               when others =>
                  null;
            end case;
         end;
      end loop;

      R.Free_GC (C, GC);
      R.Close_Font (C, Font);
      R.Destroy_Window (C, Win);
   end;
   C.Close;
end Axl_Demo;
