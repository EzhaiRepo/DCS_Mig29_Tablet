"""Run every tests/**/test_*.lua with Lua 5.1 from the repository root. A test fails if it prints FAIL
or raises an error. Uses lua5.1 on PATH (GitHub Actions), else DCS's lua.dll (MIGTAB_DCS\bin).

    python -I tools/run_lua_tests.py
"""
import ctypes
import os
import shutil
import subprocess
import sys
from pathlib import Path

sys.stdout.reconfigure(encoding='utf-8')
ROOT = Path(__file__).resolve().parent.parent
os.chdir(ROOT)
tests = sorted(ROOT.glob('tests/**/test_*.lua'))
lua_exe = shutil.which('lua5.1')


def run_dll(path):
    bin_dir = Path(os.environ.get('MIGTAB_DCS', r'E:\DCS World')) / 'bin'
    os.add_dll_directory(str(bin_dir))
    lua = ctypes.CDLL(str(bin_dir / 'lua.dll'))
    lua.luaL_newstate.restype = ctypes.c_void_p
    lua.luaL_openlibs.argtypes = [ctypes.c_void_p]
    lua.luaL_loadbuffer.argtypes = [ctypes.c_void_p, ctypes.c_char_p, ctypes.c_size_t, ctypes.c_char_p]
    lua.lua_pcall.argtypes = [ctypes.c_void_p, ctypes.c_int, ctypes.c_int, ctypes.c_int]
    lua.lua_tolstring.argtypes = [ctypes.c_void_p, ctypes.c_int, ctypes.c_void_p]
    lua.lua_tolstring.restype = ctypes.c_char_p
    L = lua.luaL_newstate()
    lua.luaL_openlibs(L)
    body = path.read_text(encoding='utf-8')
    code = ("local out={};print=function(...)local t={};for i=1,select('#',...)do t[#t+1]=tostring((select(i,...)))end;"
            "out[#out+1]=table.concat(t,string.char(9))end\nlocal ok,err=pcall(function()\n" + body +
            "\nend)\nif not ok then print('FAIL lua error: '..tostring(err))end\nreturn table.concat(out,string.char(10))").encode('utf-8')
    if lua.luaL_loadbuffer(L, code, len(code), b'=' + path.name.encode()) or lua.lua_pcall(L, 0, 1, 0):
        return 'FAIL ' + lua.lua_tolstring(L, -1, None).decode('utf-8', 'replace')
    return lua.lua_tolstring(L, -1, None).decode('utf-8', 'replace')


failed = 0
for t in tests:
    if lua_exe:
        r = subprocess.run([lua_exe, str(t.relative_to(ROOT))], capture_output=True, text=True)
        text = r.stdout + (('FAIL ' + r.stderr) if r.returncode else '')
    else:
        text = run_dll(t)
    bad = 'FAIL' in text
    skipped = not bad and text.lstrip().startswith('SKIP')
    failed += bad
    counts = [l for l in text.splitlines() if l.strip().endswith('failed')]
    print(('FAILED ' if bad else 'skip   ' if skipped else 'ok     ') + t.relative_to(ROOT).as_posix()
          + (f'  ({counts[-1].strip()})' if counts else '') + ('  ' + text.strip() if skipped else ''))
    if bad:
        print('   ' + text.replace('\n', '\n   '))
print(f'{len(tests) - failed}/{len(tests)} test files passed ({"lua5.1" if lua_exe else "DCS lua.dll"})')
sys.exit(1 if failed else 0)
