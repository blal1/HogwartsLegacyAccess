// Test of native/pad.h: g++ -std=c++17 Tests/pad.cpp -o build/pad.exe && build/pad.exe
#include "../native/pad.h"
#include <cstdio>
#include <vector>
int failed = 0, n = 0;
std::vector<int> ev; PadFilter p; uint32_t t = 1000; uint16_t keep = 0; bool on = true;
int r(uint16_t b) { t += 16; return p.read(b, keep, on, t, [](int e) { ev.push_back(e); }); }
void eq(const char* what, int a, int b) { n++; if (a != b) { failed++; printf("FAILED %s: %d, not %d\n", what, a, b); } }
int main() {
    eq("plain A", r(PAD_A), PAD_A); eq("no event", ev.size(), 0); r(0);
    // View and a button: only the mod sees them
    eq("view hidden", r(PAD_VIEW), 0); eq("chord hidden", r(PAD_VIEW | PAD_UP), 0); eq("one event", ev.size(), 1); eq("code", ev[0], 2000);
    eq("held", r(PAD_VIEW | PAD_UP), 0); eq("no repeat", ev.size(), 1); eq("view gone first", r(PAD_UP), 0); eq("no map", r(0), 0); eq("still none", r(0), 0);
    // View alone: the map opens on release, for at least 60 ms and two reads, then stops
    ev.clear(); r(PAD_VIEW); eq("tap", r(0), PAD_VIEW); eq("tap 2", r(0), PAD_VIEW); t += 100; r(0); eq("tap over", r(0), 0); eq("no events", ev.size(), 0);
    t += 100; r(PAD_VIEW); r(0); t += 500; eq("slow game, second read", r(0), PAD_VIEW); eq("then over", r(0), 0);
    // Held long and let go without a button: nothing
    r(PAD_VIEW); t += 2000; eq("long", r(0), 0); eq("long 2", r(0), 0);
    // A button held before View stays with the game (running, broom boost)
    r(0x40); eq("run goes on", r(0x40 | PAD_VIEW), 0x40); r(0x40 | PAD_VIEW | PAD_DOWN); eq("chord", ev.back(), 2001); r(0x40); r(0); ev.clear();
    // Menu: the cross belongs to the mod, A only when asked
    keep = PAD_CROSS; eq("cross", r(PAD_RIGHT), 0); eq("cross code", ev[0], 3003); r(0); eq("A to the game", r(PAD_A), PAD_A); r(0);
    keep = PAD_CROSS | PAD_A; eq("A to the mod", r(PAD_A), 0); keep = 0; eq("hidden to the end", r(PAD_A), 0); r(0); eq("next A", r(PAD_A), PAD_A); r(0);
    // Handing a press back
    p.press(PAD_A, t); eq("back", r(0), PAD_A); eq("back 2", r(0), PAD_A); t += 100; r(0); eq("back over", r(0), 0);
    // Off: all goes through, nothing half
    keep = PAD_CROSS; ev.clear(); r(PAD_UP); on = false; eq("still hidden", r(PAD_UP), 0); eq("others pass", r(PAD_UP | PAD_A), PAD_A); r(0);
    eq("off passes", r(PAD_UP), PAD_UP); eq("view passes", r(PAD_VIEW), PAD_VIEW); r(0); eq("one", ev.size(), 1); on = true; eq("no late tap", r(0), 0);
    printf("pad: %d checks, %d failed\n", n, failed); return failed != 0;
}
