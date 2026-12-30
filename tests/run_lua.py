"""Run Lua tests using the installed shared library when the CLI is unavailable."""
import ctypes
import ctypes.util
import os
from pathlib import Path
os.chdir(Path(__file__).resolve().parents[1])
lib = ctypes.CDLL(ctypes.util.find_library("lua5.4") or "liblua5.4.so.0")
lib.luaL_newstate.restype = ctypes.c_void_p
lib.luaL_openlibs.argtypes = [ctypes.c_void_p]
lib.luaL_loadfilex.argtypes = [ctypes.c_void_p, ctypes.c_char_p, ctypes.c_char_p]
lib.lua_pcallk.argtypes = [ctypes.c_void_p, ctypes.c_int, ctypes.c_int, ctypes.c_int, ctypes.c_longlong, ctypes.c_void_p]
lib.lua_tolstring.argtypes = [ctypes.c_void_p, ctypes.c_int, ctypes.c_void_p]
lib.lua_tolstring.restype = ctypes.c_char_p
lib.lua_close.argtypes = [ctypes.c_void_p]
state = lib.luaL_newstate()
try:
    lib.luaL_openlibs(state)
    status = lib.luaL_loadfilex(state, b"tests/core_test.lua", None)
    if not status:
        status = lib.lua_pcallk(state, 0, -1, 0, 0, None)
    if status:
        raise SystemExit(lib.lua_tolstring(state, -1, None).decode())
finally:
    lib.lua_close(state)
