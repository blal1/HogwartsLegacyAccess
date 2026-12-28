// What the mod takes from a game controller and what the game still sees. No Windows calls here: Tests/pad.cpp runs it alone.
#pragma once
#include <cstdint>

// Bits as XInput gives them.
const uint16_t PAD_UP = 1, PAD_DOWN = 2, PAD_LEFT = 4, PAD_RIGHT = 8, PAD_VIEW = 0x20, PAD_A = 0x1000;
const uint16_t PAD_CROSS = PAD_UP | PAD_DOWN | PAD_LEFT | PAD_RIGHT;
const int PAD_CHORD = 2000, PAD_PLAIN = 3000;  // code of an event: this plus the number of the bit

// One controller. View (the map button) held down turns the other buttons into keys of the mod, hidden from the game.
// View alone still opens the map: the game gets it when it is let go.
struct PadFilter {
    uint16_t before = 0, hidden = 0, tap = 0;
    bool view = false, used = false;
    uint32_t viewAt = 0, tapUntil = 0;
    int tapReads = 0;

    void press(uint16_t bits, uint32_t now) { tap |= bits; tapUntil = now + 60; tapReads = 2; }

    // buttons: the real ones. keep: buttons that belong to the mod without View (a menu is open). on: the game has the focus and
    // the mod is alive. event(code) for each press. Returns the buttons for the game.
    template <class F> uint16_t read(uint16_t buttons, uint16_t keep, bool on, uint32_t now, F event) {
        const uint16_t pressed = buttons & ~before;
        before = buttons;
        if (!on) {
            // A button that the mod took stays hidden until it is let go, so the game never sees half a press.
            view = view && (buttons & PAD_VIEW); used = true; tap = 0; hidden &= buttons;
            return buttons & ~hidden & ~(view ? PAD_VIEW : 0);
        }
        if (pressed & PAD_VIEW) { view = true; used = false; viewAt = now; }
        for (int i = 0; i < 16; i++) {
            const uint16_t bit = static_cast<uint16_t>(1u << i);
            if (!(pressed & bit) || bit == PAD_VIEW) continue;
            if (view) { used = true; hidden |= bit; event(PAD_CHORD + i); }
            else if (keep & bit) { hidden |= bit; event(PAD_PLAIN + i); }
        }
        if (view && !(buttons & PAD_VIEW)) {
            view = false;
            if (!used && now - viewAt < 700) press(PAD_VIEW, now);
        }
        uint16_t out = buttons & ~hidden & ~(view ? PAD_VIEW : 0);
        hidden &= buttons;
        if (tap) {
            out |= tap;
            if (tapReads > 0) tapReads--;
            if (tapReads == 0 && static_cast<int32_t>(now - tapUntil) >= 0) tap = 0;
        }
        return out;
    }
};
