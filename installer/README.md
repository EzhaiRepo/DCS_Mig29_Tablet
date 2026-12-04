# MiGTablet installer

`Manager.cs` is the whole installer: one C# 5 file for the .NET Framework 4 compiler that ships with Windows. The setup EXE is the compiled program followed by its payload:

```
MiGTablet-<version>-Setup.exe = program + payload.zip + 8-byte payload offset + "MIGTAB01"
```

`payload.zip` holds `manifest.json` (install records), `blobs/<sha256>` (file contents), and, from 1.0, `updates/*.zip`: the update packs the setup carries itself. When the setup starts, it reads those packs and then any ZIPs in an `update` folder next to it, and offers every pack they contain as a selectable feature.

## Where this source comes from

Until 1.0, the installer source was not in the repository (#10).

- **0.6.24 (shipped as setup 0.6.25):** `MiGTablet-Reconstruction/Manager.cs` on the maintainer's PC, which compiles to the shipped program byte for byte (SHA-256 `5132541691a0…`).
- **0.6.26:** Codex built it, but its source was not on the maintainer's PC. The first commit of this folder is the 0.6.24 source with the three changes decoded from the shipped 0.6.26 program:
  - the version, now 0.6.26;
  - the `compatibleUpdateHashes` allow-list for packs made for another DCS version;
  - re-applying a patch when a DCS update put the stock file back.

  Compiled, it matches the shipped 0.6.26 program instruction for instruction: 7,201 instructions, no method different.
- **1.0:** the following commits.

## Build

```
python -I tools/build_installer.py <base setup EXE> <folder of update ZIPs> <output EXE>
```

The script compiles `Manager.cs` with `C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe`. It takes the base payload (`manifest.json` and blobs) from the given setup, adds the ZIPs as `updates/*.zip`, and puts their hashes on the allow-list. Then it writes the EXE.

That compiler does not build byte-identical output twice, so a rebuilt EXE differs from the released one. `BASELINE.txt` records the released EXE.
