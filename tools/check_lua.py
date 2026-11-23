"""Compile-check every Lua file under packs/ with Lua 5.1 (the version DCS uses). Nothing is executed.

    python -I tools/check_lua.py

Uses, in this order:
  1. `luac5.1` or `luac` on PATH (GitHub Actions installs lua5.1)
  2. DCS's own lua.dll, from MIGTAB_DCS\\bin (default E:\\DCS World\\bin)
"""
import ctypes
import os
import shutil
import subprocess
import sys
from pathlib import Path

sys.stdout.reconfigure(encoding='utf-8')
ROOT = Path(__file__).resolve().parent.parent
files = sorted(p for p in (ROOT / 'packs').rglob('*.lua') if p.is_file())


def with_luac(luac):
    bad = []
    for p in files:
        r = subprocess.run([luac, '-p', '-'], input=p.read_bytes(), capture_output=True)
        if r.returncode:
            bad.append((p, r.stderr.decode('utf-8', 'replace').strip().replace('stdin:', '')))
    return bad


def with_dcs_dll():
    bin_dir = Path(os.environ.get('MIGTAB_DCS', r'E:\DCS World')) / 'bin'
    os.add_dll_directory(str(bin_dir))
    lua = ctypes.CDLL(str(bin_dir / 'lua.dll'))
    lua.luaL_newstate.restype = ctypes.c_void_p
    lua.luaL_loadbuffer.argtypes = [ctypes.c_void_p, ctypes.c_char_p, ctypes.c_size_t, ctypes.c_char_p]
    lua.lua_tolstring.argtypes = [ctypes.c_void_p, ctypes.c_int, ctypes.c_void_p]
    lua.lua_tolstring.restype = ctypes.c_char_p
    lua.lua_settop.argtypes = [ctypes.c_void_p, ctypes.c_int]
    L = lua.luaL_newstate()
    bad = []
    for p in files:
        code = p.read_bytes()
        if lua.luaL_loadbuffer(L, code, len(code), b'=' + p.name.encode()) != 0:
            bad.append((p, lua.lua_tolstring(L, -1, None).decode('utf-8', 'replace')))
        lua.lua_settop(L, 0)
    return bad


luac = shutil.which('luac5.1') or shutil.which('luac')
if luac:
    how, bad = luac, with_luac(luac)
else:
    how, bad = 'DCS lua.dll', with_dcs_dll()
for p, err in bad:
    print(f'SYNTAX ERROR {p.relative_to(ROOT).as_posix()}: {err}')
print(f'{len(files) - len(bad)}/{len(files)} Lua files compile ({how})')
sys.exit(1 if bad else 0)
