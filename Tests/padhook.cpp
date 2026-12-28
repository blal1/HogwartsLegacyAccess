// The real DLL in a process that asks a false XInput, as the game does: scripts/test_pad.py builds and runs it.
#include <windows.h>
#include <xinput.h>
#include <cstdio>
extern "C" {
#include "lua.h"
#include "lauxlib.h"
#include "lualib.h"
}
extern "C" DWORD WINAPI FakeGet(DWORD, XINPUT_STATE*);
extern "C" __declspec(dllimport) WORD g_buttons;
static int fail = 0;
static void eq(const char* w, int a, int b) { if (a != b) { fail++; printf("FAILED %s: %d, not %d\n", w, a, b); } }
static int call(lua_State* L, const char* f, int arg, int results) {
    lua_getglobal(L, "b"); lua_getfield(L, -1, f); lua_pushinteger(L, arg); lua_call(L, 1, results);
    const int r = results ? static_cast<int>(lua_tointegerx(L, -results, nullptr)) : 0; lua_settop(L, 0); return r;
}
int main() {
    lua_State* L = luaL_newstate(); luaL_openlibs(L);
    if (luaL_dostring(L, "b = assert(package.loadlib('hla_bridge.dll', 'luaopen_hla_bridge'))()")) { puts(lua_tostring(L, -1)); return 1; }
    XINPUT_STATE s = {};
    eq("waiting", call(L, "pad", 0, 2), 1);
    for (int i = 0; i < 40 && call(L, "pad", 0, 2) != 2; i++) Sleep(50);
    eq("in place", call(L, "pad", 0, 2), 2);
    g_buttons = 0x1000;
    eq("result", FakeGet(0, &s), 0); eq("A arrives", s.Gamepad.wButtons, 0x1000);
    eq("no controller 2", FakeGet(1, &s), ERROR_DEVICE_NOT_CONNECTED);
    lua_getglobal(L, "b"); lua_getfield(L, -1, "pad"); lua_call(L, 0, 2); eq("counted", static_cast<int>(lua_tointegerx(L, -1, nullptr)), 1); lua_settop(L, 0);
    // This window-less process never has the focus: all must go through and nothing may be reported.
    call(L, "padkeep", 15, 0); g_buttons = 0x21; FakeGet(0, &s); eq("no focus", s.Gamepad.wButtons, 0x21); eq("no event", call(L, "key", 0, 1), 0);
    printf("pad hook: %d failed\n", fail); fflush(stdout); TerminateProcess(GetCurrentProcess(), fail != 0);
}
