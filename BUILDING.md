# Building the ZX81 tape image

The standalone recipe uses Windows, Python 3, [uv](https://docs.astral.sh/uv/), [pyz80 1.3.0](https://pypi.org/project/pyz80/1.3.0/), and the Windows binaries from [ZXTools](https://github.com/charlierobson/zxtools/tree/1880692667e80681a7773d65fe34009bed21ef5b). Obtain `zxtext2p.exe` and `zxtool.exe` separately and put them in the same directory. The builder checks their SHA-256 digests. The tools, emulator, and ROM are not bundled, and building does not require the Apple II original or a ZX81 ROM.

From the extracted archive's root, in PowerShell:

```powershell
$env:ZX81_ZXTOOLS = 'C:/path/to/zxtools/bin-win'
python -B rebuild.py
```

The first run may download `pyz80==1.3.0` through uv. If the tool is already cached, `python -B rebuild.py --offline` runs the same build without network access.

The result is `rebuilt/Sargon-III-ZX81-16K.p` (13,455 bytes). SHA-256:

```text
e8bd7f934381bd8b3233b32b4966a6385aca28e77f89351b39ba444b91fb25bd
```

The script assembles the linked Z80 listing and checks the resident payload and the separately emitted reference copy of the decoded cold-start overlay. It then tokenizes the BASIC shell, replaces the line-1 REM payload, sets autostart to line 10, and compresses the initially empty display file while adjusting affected pointers. It checks the complete image hash before writing the result. The shipped `.p` is **not** a build input.
