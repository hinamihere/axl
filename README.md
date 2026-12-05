# axl

*Ada X11 Library*: a pure-Ada client for the X11 wire protocol. No Xlib, no XCB, no C
libraries; it talks to the X server directly over a Unix socket.

Written for the [Lemma](https://github.com/hinamihere/lemma) window manager and its
bar, but usable by any Ada program.

## What's in it

| Package | Purpose |
|---|---|
| `Axl.Connection` | Connect, authenticate (`MIT-MAGIC-COOKIE-1`), setup, XIDs, buffering, replies, events; single-threaded or reader-task mode |
| `Axl.Requests` | Typed core requests (windows, properties, atoms, input, fonts, drawing, cursors, extensions) |
| `Axl.Events` | Decoded events as a variant record |
| `Axl.Errors` | Error and request names, e.g. `BadWindow in MapWindow(0x1a00003)` |
| `Axl.Atoms` | Batched interning of a whole enumeration of atoms in one round trip |
| `Axl.Keyboard`, `Axl.Keysyms` | Keyboard and modifier mapping, keysym names (generated from `keysymdef.h`) |
| `Axl.Ext.Randr` | RANDR 1.5 monitors and hotplug notifications |
| `Axl.Wire` | Little-endian encoding primitives, proven with SPARK |

## Example

```ada
C : Axl.Connection.Connection;
W : Window_Id;
...
C.Open;
W := Window_Id (C.New_Id);
Requests.Create_Window (C, W, C.Default_Screen.Root, (0, 0, 400, 140));
Requests.Map_Window (C, W);
loop
   C.Wait_Event (M);
   ...
end loop;
```

See `demo/axl_demo.adb` for a complete program.

## Building and testing

```
alr build
cd tests && alr build && bin/test_main
```

Set `AXL_TEST_DISPLAY=:99` with an `Xvfb :99` running to include the live tests.
`scripts/ci.sh` runs everything CI runs, including the SPARK proofs.

## License

LGPL-3.0-or-later; see [COPYING.LESSER](COPYING.LESSER) and [COPYING](COPYING).
