// The three things pkg/ui needs that Blood code without caps cannot provide: the embedded
// textures, the path of the bundled fonts, and the switch to software rendering.
#include <stdint.h>
#include <string.h>
#include <windows.h>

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

static const struct { const uint8_t *data; size_t len; } MASKS[] = {
    { BAR, sizeof BAR }, { CHIP, sizeof CHIP }, { GRIME, sizeof GRIME },
    { SPLAT, sizeof SPLAT }, { STAMP, sizeof STAMP }, { WEAR, sizeof WEAR },
};

// Copies packed mask `ix` and returns its length, or 0 if it does not exist or does not fit.
uint64_t ez_mask(uint64_t ix, uint8_t *out, size_t cap) {
    if (ix >= sizeof MASKS / sizeof MASKS[0] || MASKS[ix].len > cap) return 0;
    memcpy(out, MASKS[ix].data, MASKS[ix].len);
    return MASKS[ix].len;
}

// pkg/ui picks the WARP rasterizer when it reads this from the environment of this process.
uint64_t ez_render_in_software(void) {
    return SetEnvironmentVariableW(L"BLOOD_UI_FORCE_WARP", L"1") ? 1 : 0;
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
