# Building the tape image

On Windows, install Python 3 and [uv](https://docs.astral.sh/uv/). Obtain `zxtext2p.exe` and `zxtool.exe` from the `bin-win` directory of [ZXTools](https://github.com/charlierobson/zxtools/tree/1880692667e80681a7773d65fe34009bed21ef5b). The builder checks both executables and uses `pyz80==1.3.0`. From this folder, run in PowerShell:

```powershell
$env:ZX81_ZXTOOLS = 'C:/path/to/zxtools/bin-win'
python -B rebuild.py
```

If the assembler package is already cached, `python -B rebuild.py --offline` performs the same build without network access.

The output `rebuilt/SARGON-EXPANDED.p` is byte-identical to [Sargon-III-ZX81-16K.p](Sargon-III-ZX81-16K.p). The delivered image is not used as a build input. SHA-256:

```text
0c57597f4d1e83af5577f1cdbe9af2177e2a8d810fcc5c9eae4f6f5b21a36c90
```

The builder assembles the supplied Z80 listing, packs the cold-start overlay, and inserts the resident machine code into the BASIC `REM` line. The tools and ROM files are not included.
