#include "../native/mouse.h"
#include <cstdio>
static int bad = 0, n = 0;
static void eq(const char* what, int got, int want) { n++; if (got != want) { bad++; printf("FAIL %s: got %d want %d\n", what, got, want); } }
int main() {
    const MouseKeys::Keys none = {}, enter = {true}, ctrl = {false, true}, right = {false, false, false, false, false, true}, up = {false, false, true};
    MouseKeys m;
    eq("press", m.step(3, true, true, enter).what, DO_LEFT_DOWN);
    eq("held", m.step(3, true, true, enter).what, 0);
    eq("release", m.step(3, true, true, none).what, DO_LEFT_UP);
    eq("aim", m.step(3, true, true, ctrl).what, DO_RIGHT_DOWN);
    eq("aim ends with the focus", m.step(3, false, true, ctrl).what, DO_RIGHT_UP);
    eq("not again while held", m.step(3, true, true, ctrl).what, 0);
    m.step(3, true, true, none);
    eq("menu open", m.step(2, true, true, enter).what, 0);
    eq("menu closes, key still held", m.step(3, true, true, enter).what, 0);
    m.step(3, true, true, none);
    eq("pointer over another window", m.step(3, true, false, enter).what, 0);
    m.step(3, true, true, none);
    eq("arrows belong to the game", m.step(3, true, true, right).dx, 0);
    eq("drawing starts in the middle", m.step(7, true, true, right).what, DO_CENTER);
    int way = 0;
    for (int i = 0; i < 200; i++) way += m.step(7, true, true, right).dx;
    eq("stays within reach", way, MouseKeys::DRAW * MouseKeys::REACH);
    eq("new direction", m.step(7, true, true, up).what, DO_CENTER);
    eq("up", m.step(7, true, true, up).dy, -MouseKeys::DRAW);
    eq("raise", m.step(11, true, true, up).dy, -MouseKeys::RAISE);
    eq("no sideways", m.step(11, true, true, right).dx, 0);
    printf("mouse: %d checks, %d failed\n", n, bad);
    return bad != 0;
}
