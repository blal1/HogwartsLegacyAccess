// Lua 5.4 C module "hla_bridge": screen reader speech through Prism, plus short stereo cues.
// Everything runs on worker threads so the game thread never waits for the screen reader.
// It never raises Lua errors: the host Lua is a different build, so unwinding across is unsafe.
#include <windows.h>
#include <mmsystem.h>
#include <atomic>
#include <cmath>
#include <condition_variable>
#include <cstdint>
#include <deque>
#include <mutex>
#include <string>
#include <thread>
#include <vector>
#include "prism.h"
extern "C" {
#include "lua.h"
#include "lauxlib.h"
}

namespace {
struct Speech { std::string text; bool interrupt; bool stop; };
struct Tone { float freq; int ms; float pan; float volume; };

std::mutex g_mutex;
std::condition_variable g_cv;
std::deque<Speech> g_speech;
std::string g_status = "starting";
std::mutex g_toneMutex;
std::condition_variable g_toneCv;
std::deque<Tone> g_tones;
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

void ToneWorker() {
    const int rate = 44100;
    WAVEFORMATEX f{};
    f.wFormatTag = WAVE_FORMAT_PCM; f.nChannels = 2; f.nSamplesPerSec = rate; f.wBitsPerSample = 16;
    f.nBlockAlign = 4; f.nAvgBytesPerSec = rate * 4;
    for (;;) {
        Tone t;
        {
            std::unique_lock<std::mutex> l(g_toneMutex);
            g_toneCv.wait(l, [] { return !g_tones.empty(); });
            t = g_tones.front(); g_tones.pop_front();
        }
        int n = rate * t.ms / 1000;
        std::vector<int16_t> buf(n * 2);
        const double pi = 3.14159265358979;
        double left = std::cos((t.pan + 1) * pi / 4), right = std::sin((t.pan + 1) * pi / 4);
        for (int i = 0; i < n; ++i) {
            double env = std::fmin(1.0, std::fmin(i, n - i) / (rate * 0.008));
            double v = std::sin(2 * pi * t.freq * i / rate) * env * t.volume * 32000;
            buf[i * 2] = static_cast<int16_t>(v * left); buf[i * 2 + 1] = static_cast<int16_t>(v * right);
        }
        HANDLE done = CreateEventW(nullptr, FALSE, FALSE, nullptr);
        HWAVEOUT h;
        if (waveOutOpen(&h, WAVE_MAPPER, &f, reinterpret_cast<DWORD_PTR>(done), 0, CALLBACK_EVENT) == MMSYSERR_NOERROR) {
            WAVEHDR hdr{}; hdr.lpData = reinterpret_cast<LPSTR>(buf.data());
            hdr.dwBufferLength = static_cast<DWORD>(buf.size() * 2);
            waveOutPrepareHeader(h, &hdr, sizeof hdr);
            if (waveOutWrite(h, &hdr, sizeof hdr) == MMSYSERR_NOERROR)
                for (int i = 0; i < 40 && !(hdr.dwFlags & WHDR_DONE); ++i) WaitForSingleObject(done, 50);
            waveOutReset(h); waveOutUnprepareHeader(h, &hdr, sizeof hdr); waveOutClose(h);
        }
        CloseHandle(done);
    }
}

void Start() {
    std::wstring dir = ModuleDir();
    std::thread(SpeechWorker, dir).detach();
    std::thread(ToneWorker).detach();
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
float Num(lua_State* L, int i, float def, float lo, float hi) {
    int ok = 0; double v = lua_tonumberx(L, i, &ok);
    if (!ok || !(v == v)) return def;
    return static_cast<float>(v < lo ? lo : v > hi ? hi : v);
}
int l_tone(lua_State* L) {
    Tone t{Num(L, 1, 660, 50, 8000), static_cast<int>(Num(L, 2, 80, 10, 1000)), Num(L, 3, 0, -1, 1), Num(L, 4, 0.3f, 0, 1)};
    { std::lock_guard<std::mutex> l(g_toneMutex); if (g_tones.size() < 4) g_tones.push_back(t); }
    g_toneCv.notify_one();
    return 0;
}
int l_focused(lua_State* L) {
    DWORD pid = 0;
    GetWindowThreadProcessId(GetForegroundWindow(), &pid);
    lua_pushboolean(L, pid == GetCurrentProcessId());
    return 1;
}
}  // namespace

extern "C" __declspec(dllexport) int luaopen_hla_bridge(lua_State* L) {
    std::call_once(g_once, Start);
    lua_createtable(L, 0, 5);
    lua_pushcclosure(L, l_focused, 0); lua_setfield(L, -2, "focused");
    lua_pushcclosure(L, l_speak, 0); lua_setfield(L, -2, "speak");
    lua_pushcclosure(L, l_stop, 0); lua_setfield(L, -2, "stop");
    lua_pushcclosure(L, l_status, 0); lua_setfield(L, -2, "status");
    lua_pushcclosure(L, l_tone, 0); lua_setfield(L, -2, "tone");
    return 1;
}
