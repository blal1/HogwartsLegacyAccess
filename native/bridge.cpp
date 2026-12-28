// Lua 5.4 C module "hla_bridge": screen reader speech through Prism, plus positional WAV cues.
// Everything runs on worker threads so the game thread never waits for the screen reader.
// It never raises Lua errors: the host Lua is a different build, so unwinding across is unsafe.
#include <windows.h>
#include <mmsystem.h>
#include <xinput.h>
#include <atomic>
#include <cmath>
#include <condition_variable>
#include <algorithm>
#include <cstdint>
#include <cstring>
#include <deque>
#include <fstream>
#include <iterator>
#include <map>
#include <memory>
#include <mutex>
#include <string>
#include <thread>
#include <vector>
#include "prism.h"
#include "pad.h"
#include "mouse.h"
extern "C" {
#include "lua.h"
#include "lauxlib.h"
}

namespace {
struct Speech { std::string text; bool interrupt; bool stop; };
using Clip = std::shared_ptr<std::vector<float>>;  // mono, 44100 Hz
struct Voice { Clip clip; double pos, step; float left, right; int delayL, delayR; float smooth, lowL = 0, lowR = 0; };

std::mutex g_mutex;
std::condition_variable g_cv;
std::deque<Speech> g_speech;
std::string g_status = "starting";
const int kRate = 44100;
std::mutex g_soundMutex;
std::condition_variable g_soundCv;
std::vector<Voice> g_voices;
std::map<std::string, Clip> g_clips;
std::wstring g_soundDir;
std::once_flag g_once;

template <class T> bool Load(HMODULE m, const char* name, T& out) {
    out = reinterpret_cast<T>(reinterpret_cast<void*>(GetProcAddress(m, name)));
    return out != nullptr;
}
void SetStatus(const std::string& s) { std::lock_guard<std::mutex> l(g_mutex); g_status = s; }

std::wstring ModuleDir() {
    HMODULE self = nullptr;
    // PIN: a mod reload closes the Lua state, which would otherwise unload this DLL under its threads.
    GetModuleHandleExW(GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS | GET_MODULE_HANDLE_EX_FLAG_PIN,
                       reinterpret_cast<LPCWSTR>(&ModuleDir), &self);
    std::wstring path(32768, L'\0');
    path.resize(GetModuleFileNameW(self, &path[0], static_cast<DWORD>(path.size())));
    return path.substr(0, path.find_last_of(L"\\/") + 1);
}

void SpeechWorker(std::wstring dir) {
    HMODULE m = LoadLibraryW((dir + L"prism.dll").c_str());
    if (!m) { SetStatus("error: prism.dll not loaded, code " + std::to_string(GetLastError())); return; }
    decltype(&prism_config_init) configInit; decltype(&prism_init) init;
    decltype(&prism_registry_create_best) createBest; decltype(&prism_backend_free) freeBackend;
    decltype(&prism_backend_name) backendName; decltype(&prism_backend_get_features) features;
    decltype(&prism_backend_initialize) initialize; decltype(&prism_backend_output) output;
    decltype(&prism_backend_speak) speak; decltype(&prism_backend_stop) stop;
    if (!(Load(m, "prism_config_init", configInit) && Load(m, "prism_init", init) &&
          Load(m, "prism_registry_create_best", createBest) && Load(m, "prism_backend_free", freeBackend) &&
          Load(m, "prism_backend_name", backendName) && Load(m, "prism_backend_get_features", features) &&
          Load(m, "prism_backend_initialize", initialize) && Load(m, "prism_backend_output", output) &&
          Load(m, "prism_backend_speak", speak) && Load(m, "prism_backend_stop", stop))) {
        SetStatus("error: prism.dll has missing exports"); return;
    }
    PrismConfig cfg = configInit();
    PrismContext* ctx = init(&cfg);
    if (!ctx) { SetStatus("error: prism_init failed"); return; }
    PrismBackend* backend = nullptr;
    uint64_t caps = 0;
    auto connect = [&] {
        if (backend) { freeBackend(backend); backend = nullptr; }
        backend = createBest(ctx);
        if (!backend) { SetStatus("error: no speech backend"); return false; }
        PrismError e = initialize(backend);
        if (e != PRISM_OK && e != PRISM_ERROR_ALREADY_INITIALIZED) {
            SetStatus("error: backend init " + std::to_string(e)); return false;
        }
        caps = features(backend);
        const char* n = backendName(backend);
        SetStatus(std::string("ok: ") + (n ? n : "?"));
        return true;
    };
    connect();
    auto say = [&](const Speech& s) {
        if (!backend) return false;
        if (s.stop) return stop(backend) == PRISM_OK;
        // Bit 5 is OUTPUT (speech and braille), see PrismInterop in the template.
        PrismError e = (caps & (1ull << 5)) ? output(backend, s.text.c_str(), s.interrupt)
                                            : speak(backend, s.text.c_str(), s.interrupt);
        return e == PRISM_OK;
    };
    for (;;) {
        Speech s;
        {
            std::unique_lock<std::mutex> l(g_mutex);
            g_cv.wait(l, [] { return !g_speech.empty(); });
            s = std::move(g_speech.front());
            g_speech.pop_front();
        }
        if (!say(s) && !s.stop && connect()) say(s);  // the screen reader was restarted or changed
    }
}

uint32_t U32(const std::vector<char>& b, size_t o) { uint32_t v = 0; if (o + 4 <= b.size()) memcpy(&v, &b[o], 4); return v; }

// Reads a 16-bit mono 44100 Hz WAV file; an unusable file gives an empty clip (silence).
Clip LoadClip(const std::string& name) {
    auto clip = std::make_shared<std::vector<float>>();
    for (char c : name) if (!((c >= 'a' && c <= 'z') || c == '_')) return clip;
    std::ifstream f((g_soundDir + std::wstring(name.begin(), name.end()) + L".wav").c_str(), std::ios::binary);
    std::vector<char> b((std::istreambuf_iterator<char>(f)), {});
    if (b.size() < 44 || memcmp(&b[0], "RIFF", 4) || memcmp(&b[8], "WAVE", 4)) return clip;
    bool ok = false;
    for (size_t o = 12; o + 8 <= b.size();) {
        size_t n = U32(b, o + 4), body = o + 8;
        if (!memcmp(&b[o], "fmt ", 4) && body + 16 <= b.size())
            ok = U32(b, body) == 0x00010001u && U32(b, body + 4) == static_cast<uint32_t>(kRate) && b[body + 14] == 16;
        if (!memcmp(&b[o], "data", 4) && ok) {
            if (n > b.size() - body) n = b.size() - body;
            clip->resize(n / 2);
            for (size_t i = 0; i < n / 2; ++i) { int16_t v; memcpy(&v, &b[body + i * 2], 2); (*clip)[i] = v / 32768.0f; }
        }
        o = body + n + (n & 1);
    }
    return clip;
}

// Angle in degrees from straight ahead, positive to the right. The far ear is quieter and later; behind is duller.
Voice MakeVoice(Clip clip, double angle, double volume, double pitch) {
    const double rad = angle * 3.14159265358979 / 180, side = std::sin(rad), back = std::fmax(0.0, -std::cos(rad));
    Voice v{};
    v.clip = std::move(clip); v.pos = 0; v.step = pitch;
    v.left = static_cast<float>(volume * std::cos((side * 0.9 + 1) * 3.14159265358979 / 4));
    v.right = static_cast<float>(volume * std::sin((side * 0.9 + 1) * 3.14159265358979 / 4));
    v.delayL = side > 0 ? static_cast<int>(side * 0.00065 * kRate) : 0;
    v.delayR = side < 0 ? static_cast<int>(-side * 0.00065 * kRate) : 0;
    v.smooth = static_cast<float>(1.0 - 0.85 * back);
    return v;
}
float At(const Voice& v, double pos) {
    if (pos < 0) return 0;
    size_t i = static_cast<size_t>(pos);
    if (i + 1 >= v.clip->size()) return 0;
    float f = static_cast<float>(pos - i);
    return (*v.clip)[i] * (1 - f) + (*v.clip)[i + 1] * f;
}
bool Mix(Voice& v, float* out, int frames) {
    for (int i = 0; i < frames; ++i, v.pos += v.step) {
        v.lowL += v.smooth * (At(v, v.pos - v.delayL * v.step) - v.lowL);
        v.lowR += v.smooth * (At(v, v.pos - v.delayR * v.step) - v.lowR);
        out[i * 2] += v.lowL * v.left; out[i * 2 + 1] += v.lowR * v.right;
    }
    return v.pos < static_cast<double>(v.clip->size()) + 64 * v.step;
}

// The clip of a name. The file is read outside the lock: a slow disk must not hold up the mixer. Game's thread and start only.
Clip FindClip(const std::string& name) {
    {
        std::lock_guard<std::mutex> l(g_soundMutex);
        auto it = g_clips.find(name);
        if (it != g_clips.end()) return it->second;
    }
    Clip clip = LoadClip(name);
    std::lock_guard<std::mutex> l(g_soundMutex);
    return g_clips.emplace(name, std::move(clip)).first->second;
}
// All sounds are read before the first one is needed.
void LoadAll() {
    WIN32_FIND_DATAW d;
    HANDLE h = FindFirstFileW((g_soundDir + L"*.wav").c_str(), &d);
    if (h == INVALID_HANDLE_VALUE) return;
    do {
        std::string name;
        for (const wchar_t* c = d.cFileName; *c && *c != L'.'; ++c) name += *c < 128 ? static_cast<char>(*c) : '?';
        FindClip(name);
    } while (FindNextFileW(h, &d));
    FindClose(h);
}

void SoundWorker() {
    LoadAll();
    // A game that keeps every core busy must not starve the mixer: that would be heard as crackling.
    SetThreadPriority(GetCurrentThread(), THREAD_PRIORITY_TIME_CRITICAL);
    const int frames = kRate / 50, count = 4;  // 4 buffers of 20 ms
    float gain = 1;  // many sounds at once: turned down together instead of being distorted
    WAVEFORMATEX f{};
    f.wFormatTag = WAVE_FORMAT_PCM; f.nChannels = 2; f.nSamplesPerSec = kRate; f.wBitsPerSample = 16;
    f.nBlockAlign = 4; f.nAvgBytesPerSec = kRate * 4;
    HANDLE done = CreateEventW(nullptr, FALSE, FALSE, nullptr);
    for (;;) {
        { std::unique_lock<std::mutex> l(g_soundMutex); g_soundCv.wait(l, [] { return !g_voices.empty(); }); }
        HWAVEOUT h;  // opened when needed, so a change of the default device is followed
        if (waveOutOpen(&h, WAVE_MAPPER, &f, reinterpret_cast<DWORD_PTR>(done), 0, CALLBACK_EVENT) != MMSYSERR_NOERROR) {
            { std::lock_guard<std::mutex> l(g_soundMutex); g_voices.clear(); }
            Sleep(500); continue;
        }
        std::vector<int16_t> pcm[count]; WAVEHDR hdr[count] = {};
        for (int i = 0; i < count; ++i) {
            pcm[i].assign(frames * 2, 0);
            hdr[i].lpData = reinterpret_cast<LPSTR>(pcm[i].data()); hdr[i].dwBufferLength = frames * 4;
            waveOutPrepareHeader(h, &hdr[i], sizeof hdr[i]); hdr[i].dwFlags |= WHDR_DONE;
        }
        int silent = 0, stuck = 0; bool ok = true;
        for (int i = 0; ok && silent < 100 && stuck < 50; i = (i + 1) % count) {  // closes after 2 s of silence
            stuck = 0;
            while (!(hdr[i].dwFlags & WHDR_DONE) && stuck < 50) { WaitForSingleObject(done, 20); ++stuck; }
            std::vector<float> mix(frames * 2, 0.0f);
            {
                std::lock_guard<std::mutex> l(g_soundMutex);
                silent = g_voices.empty() ? silent + 1 : 0;
                for (size_t k = 0; k < g_voices.size();)
                    if (Mix(g_voices[k], mix.data(), frames)) ++k; else g_voices.erase(g_voices.begin() + k);
            }
            float peak = 0;
            for (float s : mix) peak = std::fmax(peak, std::fabs(s));
            const float want = peak > 0.95f ? 0.95f / peak : 1.0f, from = gain;
            gain = want < gain ? want : std::fmin(want, gain + 0.05f);  // down at once, up again in small steps
            for (int k = 0; k < frames; ++k) {
                const float g = from + (gain - from) * std::fmin(1.0f, k / 64.0f);
                for (int c = k * 2; c < k * 2 + 2; ++c) pcm[i][c] = static_cast<int16_t>(std::fmax(-1.0f, std::fmin(1.0f, mix[c] * g)) * 32000);
            }
            hdr[i].dwFlags &= ~WHDR_DONE;
            ok = waveOutWrite(h, &hdr[i], sizeof hdr[i]) == MMSYSERR_NOERROR;
        }
        waveOutReset(h);
        for (auto& x : hdr) waveOutUnprepareHeader(h, &x, sizeof x);
        waveOutClose(h);
    }
}

void Start() {
    std::wstring dir = ModuleDir();
    std::thread(SpeechWorker, dir).detach();
    g_soundDir = dir + L"..\\Sounds\\";
    std::thread(SoundWorker).detach();
}
void Enqueue(Speech s) {
    {
        std::lock_guard<std::mutex> l(g_mutex);
        if (s.interrupt || s.stop) g_speech.clear();
        if (g_speech.size() > 30) g_speech.pop_front();
        g_speech.push_back(std::move(s));
    }
    g_cv.notify_one();
}

int l_speak(lua_State* L) {
    size_t len = 0;
    const char* t = lua_type(L, 1) == LUA_TSTRING ? lua_tolstring(L, 1, &len) : nullptr;
    if (t && len) Enqueue({std::string(t, len), lua_toboolean(L, 2) != 0, false});
    return 0;
}
int l_stop(lua_State*) { Enqueue({"", false, true}); return 0; }
int l_status(lua_State* L) {
    std::string s; { std::lock_guard<std::mutex> l(g_mutex); s = g_status; }
    lua_pushlstring(L, s.data(), s.size());
    return 1;
}
// While blocking, the up and down arrows never reach the game's window. UE4SS reads the keyboard state, so the mod still gets them.
std::atomic<bool> g_block{false};
bool g_swallowed[2] = {false, false};  // window thread only
LRESULT CALLBACK MessageHook(int code, WPARAM removed, LPARAM l) {
    if (code == HC_ACTION) {
        MSG* m = reinterpret_cast<MSG*>(l);
        if ((m->message == WM_KEYDOWN || m->message == WM_KEYUP) && (m->wParam == VK_UP || m->wParam == VK_DOWN)) {
            bool& s = g_swallowed[m->wParam == VK_DOWN];
            // A release is hidden only if its press was, so the game never keeps a key "down".
            const bool hide = m->message == WM_KEYDOWN ? g_block.load() : s;
            if (removed == PM_REMOVE) s = m->message == WM_KEYDOWN && hide;
            if (hide) m->message = WM_NULL;
        }
    }
    return CallNextHookEx(nullptr, code, removed, l);
}
// block(on) -> true when the hook is in place
int l_block(lua_State* L) {
    static HHOOK hook = nullptr;
    static DWORD hooked = 0;
    const bool on = lua_toboolean(L, 1) != 0;
    DWORD pid = 0, tid = GetWindowThreadProcessId(GetForegroundWindow(), &pid);
    if (on && pid == GetCurrentProcessId() && tid != hooked) {
        if (hook) UnhookWindowsHookEx(hook);
        hook = SetWindowsHookExW(WH_GETMESSAGE, MessageHook, nullptr, tid);
        hooked = hook ? tid : 0;
    }
    g_block = on && hook;
    lua_pushboolean(L, hook != nullptr);
    return 1;
}
float Num(lua_State* L, int i, float def, float lo, float hi) {
    int ok = 0; double v = lua_tonumberx(L, i, &ok);
    if (!ok || !(v == v)) return def;
    return static_cast<float>(v < lo ? lo : v > hi ? hi : v);
}
bool ReadVoice(lua_State* L, Voice& v) {
    size_t len = 0;
    const char* t = lua_type(L, 1) == LUA_TSTRING ? lua_tolstring(L, 1, &len) : nullptr;
    if (!t || len > 40) return false;
    const Clip clip = FindClip(std::string(t, len));
    v = MakeVoice(clip, Num(L, 2, 0, -360, 360), Num(L, 3, 0.5f, 0, 1), Num(L, 4, 1, 0.25f, 4));
    return !clip->empty();
}
// play(name, angle, volume, pitch) -> true when the sound exists
int l_play(lua_State* L) {
    Voice v; bool ok = ReadVoice(L, v);
    if (ok) {
        { std::lock_guard<std::mutex> l(g_soundMutex); if (g_voices.size() < 24) g_voices.push_back(std::move(v)); }
        g_soundCv.notify_one();
    }
    lua_pushboolean(L, ok);
    return 1;
}
// measure(...) -> left and right energy of the same call, without playing it (tests)
int l_measure(lua_State* L) {
    Voice v; double e[2] = {0, 0};
    if (ReadVoice(L, v)) {
        std::vector<float> out(882 * 2); bool more = true;
        while (more) {
            std::fill(out.begin(), out.end(), 0.0f); more = Mix(v, out.data(), 882);
            for (size_t i = 0; i < out.size(); ++i) e[i & 1] += out[i] * out[i];
        }
    }
    lua_pushnumber(L, e[0]); lua_pushnumber(L, e[1]);
    return 2;
}
// Keyboard: a thread of its own notes the presses, Lua fetches them in the game's thread. No Lua call may happen in here.
std::mutex g_keyMutex;
std::vector<int> g_watched;
std::deque<int> g_pressed;
std::atomic<uint32_t> g_luaAt{0};  // when Lua last fetched the presses
std::atomic<int> g_mouse{0};
void SendMouse(int dx, int dy, DWORD flags) {
    INPUT in = {};
    in.type = INPUT_MOUSE;
    in.mi.dx = dx; in.mi.dy = dy; in.mi.dwFlags = flags;
    SendInput(1, &in, sizeof in);
}
bool Ours() {
    DWORD pid = 0;
    GetWindowThreadProcessId(GetForegroundWindow(), &pid);
    return pid == GetCurrentProcessId();
}
// Mouse made with keys. A click goes to whatever is under the pointer: only ever sent when that is the game.
void MouseStep(bool ours, bool alt) {
    static MouseKeys keys;
    static bool idle = true;
    const int mode = g_mouse.load();
    if (!mode && idle) return;
    const auto key = [](int k) { return GetAsyncKeyState(k) < 0; };
    POINT at = {};
    DWORD under = 0;
    if (GetCursorPos(&at)) GetWindowThreadProcessId(WindowFromPoint(at), &under);
    const bool on = ours && !alt && GetTickCount() - g_luaAt.load() < 1500;
    const auto o = keys.step(mode, on, under == GetCurrentProcessId(), {key(VK_RETURN), key(VK_RCONTROL), key(VK_UP), key(VK_DOWN)});
    idle = !mode;
    DWORD flags = 0;
    if (o.what & DO_LEFT_DOWN) flags |= MOUSEEVENTF_LEFTDOWN;
    if (o.what & DO_LEFT_UP) flags |= MOUSEEVENTF_LEFTUP;
    if (o.what & DO_RIGHT_DOWN) flags |= MOUSEEVENTF_RIGHTDOWN;
    if (o.what & DO_RIGHT_UP) flags |= MOUSEEVENTF_RIGHTUP;
    if (o.dy) flags |= MOUSEEVENTF_MOVE;
    if (!flags) return;
    SendMouse(0, o.dy, flags);
}
void KeyWorker() {
    bool down[256] = {};
    for (;;) {
        Sleep(8);
        DWORD pid = 0;
        GetWindowThreadProcessId(GetForegroundWindow(), &pid);
        const bool ours = pid == GetCurrentProcessId();
        const bool alt = GetAsyncKeyState(VK_MENU) < 0;
        MouseStep(ours, alt);
        std::lock_guard<std::mutex> l(g_keyMutex);
        for (int k : g_watched) {
            const bool now = GetAsyncKeyState(k) < 0;
            if (now && !down[k] && ours && g_pressed.size() < 16) g_pressed.push_back(k + (alt ? 1000 : 0));
            down[k] = now;
        }
    }
}
// watch(code): also note this key
int l_watch(lua_State* L) {
    int ok = 0; const int k = static_cast<int>(lua_tointegerx(L, 1, &ok));
    if (!ok || k < 1 || k > 255) return 0;
    std::lock_guard<std::mutex> l(g_keyMutex);
    if (std::find(g_watched.begin(), g_watched.end(), k) == g_watched.end()) g_watched.push_back(k);
    static bool started = false;
    if (!started) { started = true; std::thread(KeyWorker).detach(); }
    return 0;
}
// Game controller. The game asks XInput for its state in every frame; the mod sits in between, by the entry of the game's import
// table, and only once a controller is there. If the game never asks (another kind of input), nothing changes for it.
typedef DWORD(WINAPI* PadRead)(DWORD, XINPUT_STATE*);
std::atomic<PadRead> g_padRead{nullptr};
std::atomic<uint32_t> g_padCalls{0};
std::atomic<int> g_padKeep{0}, g_padTap{0}, g_padState{0};  // state: 0 off, 1 waiting for a controller, 2 in place, 3 not possible
DWORD WINAPI PadHook(DWORD user, XINPUT_STATE* s) {
    const DWORD r = g_padRead.load()(user, s);
    static std::mutex m;
    static PadFilter filters[4];
    static WORD last[4];
    static DWORD extra[4];
    if (r != ERROR_SUCCESS || !s || user > 3) return r;
    g_padCalls++;
    DWORD pid = 0;
    GetWindowThreadProcessId(GetForegroundWindow(), &pid);
    const uint32_t now = GetTickCount();
    // Lua fetches the presses every few frames. When it stops, the controller belongs to the game alone.
    const bool on = pid == GetCurrentProcessId() && now - g_luaAt.load() < 1500;
    std::lock_guard<std::mutex> l(m);
    if (const int t = g_padTap.exchange(0)) filters[user].press(static_cast<uint16_t>(t), now);
    const WORD out = filters[user].read(s->Gamepad.wButtons, static_cast<uint16_t>(g_padKeep.load()), on, now, [](int code) {
        std::lock_guard<std::mutex> k(g_keyMutex);
        if (g_pressed.size() < 16) g_pressed.push_back(code);
    });
    if (out != last[user]) { last[user] = out; extra[user]++; }  // a changed state needs a new packet number
    s->Gamepad.wButtons = out;
    s->dwPacketNumber += extra[user];
    return r;
}
// The place in the import table of the game that holds XInputGetState (number 2 of xinput1_3.dll).
PadRead* PadSlot() {
    BYTE* base = reinterpret_cast<BYTE*>(GetModuleHandleW(nullptr));
    const auto* nt = reinterpret_cast<IMAGE_NT_HEADERS*>(base + reinterpret_cast<IMAGE_DOS_HEADER*>(base)->e_lfanew);
    const IMAGE_DATA_DIRECTORY dir = nt->OptionalHeader.DataDirectory[IMAGE_DIRECTORY_ENTRY_IMPORT];
    if (!dir.VirtualAddress) return nullptr;
    for (auto* d = reinterpret_cast<IMAGE_IMPORT_DESCRIPTOR*>(base + dir.VirtualAddress); d->Name; d++) {
        if (_strnicmp(reinterpret_cast<char*>(base + d->Name), "xinput", 6) != 0 || !d->OriginalFirstThunk) continue;
        auto* name = reinterpret_cast<IMAGE_THUNK_DATA*>(base + d->OriginalFirstThunk);
        auto* slot = reinterpret_cast<IMAGE_THUNK_DATA*>(base + d->FirstThunk);
        for (; name->u1.AddressOfData; name++, slot++) {
            const bool found = IMAGE_SNAP_BY_ORDINAL(name->u1.Ordinal) ? IMAGE_ORDINAL(name->u1.Ordinal) == 2
                : strcmp(reinterpret_cast<IMAGE_IMPORT_BY_NAME*>(base + name->u1.AddressOfData)->Name, "XInputGetState") == 0;
            if (found) return reinterpret_cast<PadRead*>(&slot->u1.Function);
        }
    }
    return nullptr;
}
void PadWorker() {
    PadRead* slot = PadSlot();
    MEMORY_BASIC_INFORMATION info = {};
    const PadRead real = slot ? *slot : nullptr;
    const DWORD run = PAGE_EXECUTE | PAGE_EXECUTE_READ | PAGE_EXECUTE_READWRITE | PAGE_EXECUTE_WRITECOPY;
    if (!real || !VirtualQuery(reinterpret_cast<void*>(real), &info, sizeof info) || !(info.Protect & run)) { g_padState = 3; return; }
    g_padRead = real;
    for (;; Sleep(1500)) {
        bool there = false;
        XINPUT_STATE s;
        for (DWORD i = 0; i < 4 && !there; i++) there = real(i, &s) == ERROR_SUCCESS;
        if (there) break;
    }
    DWORD old = 0;
    if (!VirtualProtect(slot, sizeof *slot, PAGE_READWRITE, &old)) { g_padState = 3; return; }
    InterlockedExchangePointer(reinterpret_cast<void* volatile*>(slot), reinterpret_cast<void*>(&PadHook));
    VirtualProtect(slot, sizeof *slot, old, &old);
    g_padState = 2;
}
// pad() starts it; -> state, how often the game has asked for a connected controller
int l_pad(lua_State* L) {
    static bool started = false;
    if (!started) { started = true; g_padState = 1; std::thread(PadWorker).detach(); }
    lua_pushinteger(L, g_padState.load());
    lua_pushinteger(L, g_padCalls.load());
    return 2;
}
// padkeep(bits): these buttons belong to the mod even without View
int l_padkeep(lua_State* L) { g_padKeep = static_cast<int>(lua_tointegerx(L, 1, nullptr)) & (PAD_CROSS | PAD_A); return 0; }
// padtap(bit): hands a press back to the game
int l_padtap(lua_State* L) { g_padTap = static_cast<int>(lua_tointegerx(L, 1, nullptr)) & (PAD_CROSS | PAD_A); return 0; }

// key() -> code of the next press, 1000 more with Alt, 2000 and more for a controller (pad.h); 0 when there is none
int l_key(lua_State* L) {
    g_luaAt = GetTickCount();
    int k = 0;
    { std::lock_guard<std::mutex> l(g_keyMutex); if (!g_pressed.empty()) { k = g_pressed.front(); g_pressed.pop_front(); } }
    lua_pushinteger(L, k);
    return 1;
}
// mouse(bits): what the keys may do in place of the mouse now (mouse.h)
int l_mouse(lua_State* L) { g_mouse = static_cast<int>(lua_tointegerx(L, 1, nullptr)) & 15; return 0; }
// arrows() -> right minus left, down minus up, as held now
int l_arrows(lua_State* L) {
    const bool on = Ours();
    const auto key = [on](int k) { return on && GetAsyncKeyState(k) < 0 ? 1 : 0; };
    lua_pushinteger(L, key(VK_RIGHT) - key(VK_LEFT));
    lua_pushinteger(L, key(VK_DOWN) - key(VK_UP));
    return 2;
}
// nudge(dx, dy): moves the mouse, only while a spell is drawn
int l_nudge(lua_State* L) {
    const int x = static_cast<int>(Num(L, 1, 0, -200, 200)), y = static_cast<int>(Num(L, 2, 0, -200, 200));
    if ((g_mouse.load() & MOUSE_DRAW) && (x || y) && Ours()) SendMouse(x, y, MOUSEEVENTF_MOVE);
    return 0;
}
int l_focused(lua_State* L) {
    lua_pushboolean(L, Ours());
    return 1;
}
}  // namespace

extern "C" __declspec(dllexport) int luaopen_hla_bridge(lua_State* L) {
    std::call_once(g_once, Start);
    lua_createtable(L, 0, 12);
    lua_pushcclosure(L, l_arrows, 0); lua_setfield(L, -2, "arrows");
    lua_pushcclosure(L, l_nudge, 0); lua_setfield(L, -2, "nudge");
    lua_pushcclosure(L, l_mouse, 0); lua_setfield(L, -2, "mouse");
    lua_pushcclosure(L, l_pad, 0); lua_setfield(L, -2, "pad");
    lua_pushcclosure(L, l_padkeep, 0); lua_setfield(L, -2, "padkeep");
    lua_pushcclosure(L, l_padtap, 0); lua_setfield(L, -2, "padtap");
    lua_pushcclosure(L, l_watch, 0); lua_setfield(L, -2, "watch");
    lua_pushcclosure(L, l_key, 0); lua_setfield(L, -2, "key");
    lua_pushcclosure(L, l_block, 0); lua_setfield(L, -2, "block");
    lua_pushcclosure(L, l_focused, 0); lua_setfield(L, -2, "focused");
    lua_pushcclosure(L, l_speak, 0); lua_setfield(L, -2, "speak");
    lua_pushcclosure(L, l_stop, 0); lua_setfield(L, -2, "stop");
    lua_pushcclosure(L, l_status, 0); lua_setfield(L, -2, "status");
    lua_pushcclosure(L, l_play, 0); lua_setfield(L, -2, "play");
    lua_pushcclosure(L, l_measure, 0); lua_setfield(L, -2, "measure");
    return 1;
}
