# Windows Tests

Manual test programs for Windows-specific functionality.

## test_dll_init.c

Regression test for the DLL CRT initialization fix. Loads
boo-internal.dll at runtime and calls boo_info + boo_init to
verify the MSVC C runtime is properly initialized.

### Build

First build boo-internal.dll, then compile the test:

```
zig build -Dapp-runtime=none -Demit-exe=false
zig cc test_dll_init.c -o test_dll_init.exe -target native-native-msvc
```

### Run

From this directory:

```
copy ..\..\zig-out\lib\boo-internal.dll . && test_dll_init.exe
```

Expected output (after the CRT fix):

```
boo_info: <version string>
```

The boo_info call verifies the DLL loads and the CRT is initialized.
Before the fix, loading the DLL would crash with "access violation writing
0x0000000000000024".
