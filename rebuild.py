"""Rebuild the ZX81 tape image from the included Z80 and BASIC sources."""
import argparse
import hashlib
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parent
STEM = 'SARGON-EXPANDED'
IMAGE = 'Sargon-III-ZX81-16K.p'
IMAGE_SHA = 'e8bd7f934381bd8b3233b32b4966a6385aca28e77f89351b39ba444b91fb25bd'
NATIVE_SHA = '2863c482d6747d239f950ad62016d52cea79f7bc321b6153c420af2a6f48ac28'
ROOT_SHA = '5b25525a3dbe78e2d0962e5bd8fd31424e3583d7570958907451399a84d25418'
TOOLS = {
    'zxtext2p.exe': 'b9823b4771ef854464fbee226de0642831074fccf4e2bb033500677d7db0a3e8',
    'zxtool.exe': '600bdc1d5570b494f7ef655b7ea5d032d93c3eecbf5815abcb9737347e815dfa',
}


def require(condition, message):
    if not condition:
        raise SystemExit(message)


def digest(data):
    return hashlib.sha256(data).hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--offline', action='store_true', help='Use only cached uv packages')
    args = parser.parse_args()
    require(os.getenv('ZX81_ZXTOOLS'), 'Set ZX81_ZXTOOLS to the ZXTools bin-win directory.')
    tools = Path(os.environ['ZX81_ZXTOOLS']).resolve()
    for name, pin in TOOLS.items():
        path = tools / name
        require(path.is_file() and digest(path.read_bytes()) == pin, f'Missing or incorrect ZXTools binary: {path}')
    with tempfile.TemporaryDirectory(prefix='build-', dir=ROOT) as folder:
        work = Path(folder)

        def run(*cmd):
            subprocess.run(cmd, cwd=work, check=True)

        for ext in ('asm', 'bas'):
            name = f'{STEM}.{ext}'
            shutil.copyfile(ROOT / 'source' / name, work / name)
        flags = ['--offline'] if args.offline else []
        run('uv', 'tool', 'run', *flags, '--from', 'pyz80==1.3.0', 'pyz80',
            f'--obj={STEM}.bin', f'{STEM}.asm')
        payload = (work / f'{STEM}.bin').read_bytes()
        size = 13285
        resident, overlay = payload[:size], payload[size:]
        require(digest(resident) == NATIVE_SHA, 'Resident payload does not match its release checksum.')
        require(len(overlay) == 777 and digest(overlay) == ROOT_SHA, 'Decoded root overlay does not match its release checksum.')

        # Put the resident bytes after the REM token on BASIC line 1.
        run(str(tools / 'zxtext2p.exe'), '-o', IMAGE, f'{STEM}.bas')
        p = work / IMAGE
        (work / 'temp.q').write_bytes(b'\x00\x01' + (size + 2).to_bytes(2, 'little')
                                      + p.read_bytes()[120:121] + resident + b'\x76')
        run(str(tools / 'zxtool.exe'), IMAGE, 'insert')
        run(str(tools / 'zxtool.exe'), IMAGE, 'auto=10')
        image = bytearray(p.read_bytes())
        origin = 0x4009

        def word(address):
            index = address - origin
            return int.from_bytes(image[index:index + 2], 'little')

        # Each empty 32-character display row needs only its newline byte.
        df, vs = word(0x400c), word(0x4010)
        require(image[df-origin:vs-origin] == b'\x76' + (bytes(32) + b'\x76') * 24,
                'Unexpected initial display-file format.')
        for address in (0x400e, 0x4010, 0x4014, 0x4016, 0x401a, 0x401c, 0x4029):
            value = word(address)
            if value >= vs:
                index = address - origin
                image[index:index + 2] = (value - 768).to_bytes(2, 'little')
        image[df-origin:vs-origin] = b'\x76' * 25
        require(len(image) == 13455 and digest(image) == IMAGE_SHA, 'Tape image does not match the release checksum.')
        out = ROOT / 'rebuilt'
        out.mkdir(exist_ok=True)
        (out / IMAGE).write_bytes(image)
        print(f'{IMAGE_SHA}  rebuilt/{IMAGE} ({len(image)} bytes)')


if __name__ == '__main__':
    main()
