// What the window needs from Windows and pkg/ui does not offer: embedded textures, the path of the
// bundled fonts, software rendering with few threads, the title bar, and one setting it reads.
// Nothing here changes the machine: every setter acts on this process or its window only.
#include <stdint.h>
#include <string.h>
#include <windows.h>
#include <dwmapi.h>
#include <uxtheme.h>

static const uint8_t BAR[] = {
#embed "../assets/tex/bar.z"
};
static const uint8_t CHIP[] = {
#embed "../assets/tex/chip.z"
};
static const uint8_t GRIME[] = {
#embed "../assets/tex/grime.z"
};
static const uint8_t SPLAT[] = {
#embed "../assets/tex/splat.z"
};
static const uint8_t STAMP[] = {
#embed "../assets/tex/stamp.z"
};
static const uint8_t WEAR[] = {
#embed "../assets/tex/wear.z"
};

static const uint8_t HATCH[] = {
#embed "../assets/tex/hatch.z"
};
static const uint8_t MARK[] = {
#embed "../assets/tex/mark.z"
};
static const uint8_t ICON_SMALL_PNG[] = {
#embed "../assets/icon-16.png"
};
static const uint8_t ICON_BIG_PNG[] = {
#embed "../assets/icon-48.png"
};

static const struct { const uint8_t *data; size_t len; } MASKS[] = {
    { BAR, sizeof BAR }, { CHIP, sizeof CHIP }, { GRIME, sizeof GRIME },
    { SPLAT, sizeof SPLAT }, { STAMP, sizeof STAMP }, { WEAR, sizeof WEAR },
    { HATCH, sizeof HATCH }, { MARK, sizeof MARK },
};

// Copies packed mask `ix` and returns its length, or 0 if it does not exist or does not fit.
uint64_t ez_mask(uint64_t ix, uint8_t *out, size_t cap) {
    if (ix >= sizeof MASKS / sizeof MASKS[0] || MASKS[ix].len > cap) return 0;
    memcpy(out, MASKS[ix].data, MASKS[ix].len);
    return MASKS[ix].len;
}

// WARP starts one worker per CPU it may use. Each keeps about half a megabyte, and they spin while
// waiting, so a small animation on 32 CPUs burned a dozen of them. RENDER_CPUS is plenty for this
// window and it bounds both. The limit is for this whole process and only for it.
#define RENDER_CPUS 1

// pkg/ui picks the WARP rasterizer when it reads this from the environment of this process.
uint64_t ez_render_in_software(void) {
    DWORD_PTR left = 0, system = 0, few = 0;
    if (GetProcessAffinityMask(GetCurrentProcess(), &left, &system)) {
        for (int i = 0; i < RENDER_CPUS && left != 0; i++) {
            few |= left & (~left + 1);
            left &= left - 1;
        }
        if (few != 0) (void)SetProcessAffinityMask(GetCurrentProcess(), few);
    }
    return SetEnvironmentVariableW(L"BLOOD_UI_FORCE_WARP", L"1") ? 1 : 0;
}

// No wait is longer than this, so a clock that misbehaves cannot freeze the window.
#define WAIT_MAX_MS 100

static HANDLE timer;
static bool is_timer_denied;
static HICON icons[2];

// Sleeps for `ns`, rounded up to whole ms, or until there is input of the kinds in `wake`.
static void wait_plain(uint64_t ns, DWORD wake) {
    uint64_t ms = ns / 1000000 + (ns % 1000000 != 0);
    (void)MsgWaitForMultipleObjectsEx(0, NULL, ms < WAIT_MAX_MS ? (DWORD)ms : WAIT_MAX_MS, wake, MWMO_INPUTAVAILABLE);
}

void ez_wait_plain(uint64_t ns) { wait_plain(ns, QS_INPUT); }

// Sleeps for `ns` or until there is input of the kinds in `wake`. The plain timeouts of Windows are
// only good to 16 ms, a whole frame, hence the precise timer. Without it (before Windows 10 1803,
// or out of handles) the plain wait paces frames less evenly.
static void wait_precise(uint64_t ns, DWORD wake) {
    if (!timer && !is_timer_denied) timer = CreateWaitableTimerExW(NULL, NULL, CREATE_WAITABLE_TIMER_HIGH_RESOLUTION, TIMER_ALL_ACCESS);
    LARGE_INTEGER due = { .QuadPart = -(LONGLONG)(ns / 100) };
    if (!timer || !SetWaitableTimer(timer, &due, 0, NULL, NULL, FALSE)) { wait_plain(ns, wake); return; }
    (void)MsgWaitForMultipleObjectsEx(1, &timer, WAIT_MAX_MS, wake, MWMO_INPUTAVAILABLE);
}

void ez_wait_for_input(uint64_t ns) { wait_precise(ns, QS_INPUT); }

// Moves of the pointer do not end this wait: a mouse sends up to 8000 a second and Windows keeps
// only the last until it is asked. Buttons and keys do, so a press is still handled at its time.
void ez_wait_for_frame(uint64_t ns) { wait_precise(ns, QS_INPUT & ~QS_MOUSEMOVE); }

// Frees the timer and the icons. Call it once the window is closed: Windows does not copy icons.
void ez_release(void) {
    if (timer) (void)CloseHandle(timer);
    timer = NULL;
    for (int i = 0; i < 2; i++) {
        if (icons[i]) (void)DestroyIcon(icons[i]);
        icons[i] = NULL;
    }
}

// Seams for native_tests.blood: the plain wait never runs on a Windows that has the timer, and
// nothing outside can see whether the timer was freed.
void ez_deny_timer(uint64_t on) { is_timer_denied = on != 0; }
uint64_t ez_holds_timer(void) {
    DWORD flags;
    return timer != NULL && GetHandleInformation(timer, &flags) ? 1 : 0;
}

// Tells the window under a still pointer where the pointer is. pkg/ui looks for what is under it
// only when it moves, so a control that a new screen puts there would not react.
void ez_repeat_pointer(void) {
    POINT at;
    if (!GetCursorPos(&at)) return;
    HWND window = WindowFromPoint(at);
    if (!window || GetWindowThreadProcessId(window, NULL) != GetCurrentThreadId() || !ScreenToClient(window, &at)) return;
    (void)PostMessageW(window, WM_MOUSEMOVE, 0, MAKELPARAM(at.x, at.y));
}

// The Windows "animation effects" setting. Read only; on if it cannot be read.
uint64_t ez_animations_enabled(void) {
    BOOL on = TRUE;
    return !SystemParametersInfoW(SPI_GETCLIENTAREAANIMATION, 0, &on, 0) || on ? 1 : 0;
}

static HICON icon(const uint8_t *png, size_t len, int size) {
    return CreateIconFromResourceEx((PBYTE)png, (DWORD)len, TRUE, 0x00030000, size, size, 0);
}

static BOOL CALLBACK dress(HWND window, LPARAM unused) {
    (void)unused;
    // The input method keeps hidden windows of its own on this thread.
    if ((GetWindowLongPtrW(window, GWL_STYLE) & WS_CAPTION) != WS_CAPTION) return TRUE;
    COLORREF paper = RGB(9, 9, 9);
    WTA_OPTIONS bare = { .dwFlags = WTNCA_NODRAWCAPTION | WTNCA_NODRAWICON, .dwMask = WTNCA_NODRAWCAPTION | WTNCA_NODRAWICON };
    (void)DwmSetWindowAttribute(window, DWMWA_CAPTION_COLOR, &paper, sizeof paper);
    (void)DwmSetWindowAttribute(window, DWMWA_BORDER_COLOR, &paper, sizeof paper);
    (void)SetWindowThemeAttribute(window, WTA_NONCLIENT, &bare, sizeof bare);
    if (!icons[0]) icons[0] = icon(ICON_SMALL_PNG, sizeof ICON_SMALL_PNG, 16);
    if (!icons[1]) icons[1] = icon(ICON_BIG_PNG, sizeof ICON_BIG_PNG, 48);
    SendMessageW(window, WM_SETICON, ICON_SMALL, (LPARAM)icons[0]);
    SendMessageW(window, WM_SETICON, ICON_BIG, (LPARAM)icons[1]);
    return TRUE;
}

// Blends the title bar of this thread's windows into the page and sets their icon. The name still
// shows in the taskbar. Before Windows 11 the bar keeps the system's dark color.
void ez_dress_window(void) {
    (void)EnumThreadWindows(GetCurrentThreadId(), dress, 0);
}

static const wchar_t *const FONTS[] = { L"Anton-Regular.ttf", L"OpenMono-Regular.ttf", L"OpenMono-Bold.ttf" };
static const wchar_t *const FONT_DIRS[] = { L"assets\\fonts\\", L"..\\assets\\fonts\\" };

// Writes the UTF-8 path of font `ix`, next to the program or one folder up (a build in target/).
// Returns its length, or 0 if the file is missing. DirectWrite opens the file itself.
uint64_t ez_font(uint64_t ix, uint8_t *out, size_t cap) {
    if (ix >= sizeof FONTS / sizeof FONTS[0]) return 0;
    wchar_t path[1024];
    DWORD len = GetModuleFileNameW(NULL, path, 900);
    if (len == 0 || len >= 900) return 0;
    while (len > 0 && path[len - 1] != L'\\') len--;
    for (size_t i = 0; i < sizeof FONT_DIRS / sizeof FONT_DIRS[0]; i++) {
        path[len] = 0;
        wcscat(path, FONT_DIRS[i]);
        wcscat(path, FONTS[ix]);
        if (GetFileAttributesW(path) == INVALID_FILE_ATTRIBUTES) continue;
        int n = WideCharToMultiByte(CP_UTF8, 0, path, -1, (char *)out, (int)cap, NULL, NULL);
        return n > 0 ? (uint64_t)n - 1 : 0;
    }
    return 0;
}
