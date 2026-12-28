// Keys that take the place of the mouse: Enter is the left button, right Ctrl the right one, the arrows move it.
// Only decides; bridge.cpp reads the keys and sends the result. Tested by Tests/mouse.cpp.
#pragma once
#include <cstdlib>
enum { MOUSE_LEFT = 1, MOUSE_RIGHT = 2, MOUSE_DRAW = 4, MOUSE_HEIGHT = 8 };  // what Lua allows at this moment
enum { DO_LEFT_DOWN = 1, DO_LEFT_UP = 2, DO_RIGHT_DOWN = 4, DO_RIGHT_UP = 8, DO_CENTER = 16 };
struct MouseKeys {
    struct Keys { bool enter, ctrl, up, down, left, right; };
    struct Out { int what, dx, dy; };
    static constexpr int DRAW = 6, RAISE = 3, REACH = 50;  // pixels per step, steps away from the middle
    // on: the game has the focus and Lua is alive. over: the pointer is above the game's window, a click cannot hit anything else.
    Out step(int mode, bool on, bool over, Keys k) {
        Out o = {0, 0, 0};
        button(o, k.enter, enter_, left_, on && (mode & MOUSE_LEFT), over, DO_LEFT_DOWN, DO_LEFT_UP);
        button(o, k.ctrl, ctrl_, right_, on && (mode & MOUSE_RIGHT), over, DO_RIGHT_DOWN, DO_RIGHT_UP);
        const int x = int(k.right) - int(k.left), y = int(k.down) - int(k.up);
        if (on && (mode & MOUSE_DRAW)) {
            // The game compares the pointer with the spark: each new direction starts in the middle and stays within reach.
            if (x != x_ || y != y_) { steps_ = 0; if (x || y) o.what |= DO_CENTER; }
            else if ((x || y) && steps_ < REACH) { steps_++; o.dx = x * DRAW; o.dy = y * DRAW; }
            x_ = x; y_ = y;
        } else {
            x_ = y_ = steps_ = 0;
            if (on && (mode & MOUSE_HEIGHT)) o.dy = y * RAISE;
        }
        return o;
    }
private:
    // Only a new press counts, a key still held when a menu closes does not. What was pressed is always let go.
    static void button(Out& o, bool now, bool& was, bool& sent, bool allowed, bool over, int down, int up) {
        if (sent && (!now || !allowed)) { sent = false; o.what |= up; }
        else if (!sent && now && !was && allowed && over) { sent = true; o.what |= down; }
        was = now;
    }
    bool enter_ = false, ctrl_ = false, left_ = false, right_ = false;
    int x_ = 0, y_ = 0, steps_ = 0;
};
