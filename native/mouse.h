// Keys that take the place of the mouse: Enter is the left button, right Ctrl the right one, up and down raise an object.
// Only decides; bridge.cpp reads the keys and sends the result. Tested by Tests/mouse.cpp.
#pragma once
enum { MOUSE_LEFT = 1, MOUSE_RIGHT = 2, MOUSE_DRAW = 4, MOUSE_HEIGHT = 8 };  // what Lua allows at this moment; DRAW: nudge()
enum { DO_LEFT_DOWN = 1, DO_LEFT_UP = 2, DO_RIGHT_DOWN = 4, DO_RIGHT_UP = 8 };
struct MouseKeys {
    struct Keys { bool enter, ctrl, up, down; };
    struct Out { int what, dy; };
    static constexpr int RAISE = 3;  // pixels per step
    // on: the game has the focus and Lua is alive. over: the pointer is above the game's window, a click cannot hit anything else.
    Out step(int mode, bool on, bool over, Keys k) {
        Out o = {0, 0};
        button(o, k.enter, enter_, left_, on && (mode & MOUSE_LEFT), over, DO_LEFT_DOWN, DO_LEFT_UP);
        button(o, k.ctrl, ctrl_, right_, on && (mode & MOUSE_RIGHT), over, DO_RIGHT_DOWN, DO_RIGHT_UP);
        if (on && (mode & MOUSE_HEIGHT)) o.dy = (int(k.down) - int(k.up)) * RAISE;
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
};
