// Native UTF-8 label metrics for the bundled Text.Graphviz plugins.
#include <gvc/gvplugin_textlayout.h>
#include <string.h>
#include <stdlib.h>

#ifdef _WIN32
#define COBJMACROS
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <initguid.h>
#include <dwrite.h>

static wchar_t *wide(const char *s) {
    int n = MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, s, -1, NULL, 0);
    if (!n) return NULL;
    wchar_t *w = calloc(n, sizeof(*w));
    if (w) MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, s, -1, w, n);
    return w;
}

static bool measure(textspan_t *span, const char *family, bool bold, bool italic) {
    IDWriteFactory *factory = NULL;
    IDWriteTextFormat *format = NULL;
    IDWriteTextLayout *layout = NULL;
    DWRITE_TEXT_METRICS metrics;
    DWRITE_LINE_METRICS line;
    UINT32 count;
    bool ok = false;
    if (!_stricmp(family, "Helvetica")) family = "Arial";
    if (!_stricmp(family, "Courier")) family = "Courier New";
    wchar_t *face = wide(family), *text = wide(span->str);
    if (!face || !text) goto done;
    if (FAILED(DWriteCreateFactory(DWRITE_FACTORY_TYPE_SHARED, &IID_IDWriteFactory,
                                   (IUnknown **)&factory))) goto done;
    // Natural metrics scale linearly. Use one layout unit per Graphviz point.
    if (FAILED(IDWriteFactory_CreateTextFormat(factory, face, NULL,
            bold ? DWRITE_FONT_WEIGHT_BOLD : DWRITE_FONT_WEIGHT_NORMAL,
            italic ? DWRITE_FONT_STYLE_ITALIC : DWRITE_FONT_STYLE_NORMAL,
            DWRITE_FONT_STRETCH_NORMAL, (float)span->font->size, L"", &format))) goto done;
    if (FAILED(IDWriteTextFormat_SetWordWrapping(format, DWRITE_WORD_WRAPPING_NO_WRAP))) goto done;
    if (FAILED(IDWriteFactory_CreateTextLayout(factory, text, (UINT32)wcslen(text),
                                               format, 1e7f, 1e7f, &layout))) goto done;
    if (FAILED(IDWriteTextLayout_GetMetrics(layout, &metrics)) ||
        FAILED(IDWriteTextLayout_GetLineMetrics(layout, &line, 1, &count)) || count != 1) goto done;
    span->size.x = metrics.widthIncludingTrailingWhitespace;
    span->size.y = metrics.height;
    span->yoffset_layout = line.baseline;
    ok = true;
done:
    if (layout) IDWriteTextLayout_Release(layout);
    if (format) IDWriteTextFormat_Release(format);
    if (factory) IDWriteFactory_Release(factory);
    free(face);
    free(text);
    return ok;
}
#define METRICS_NAME "DirectWrite"
#else
#include <dlfcn.h>

// The Pango runtime is optional, including on headless machines. Use its
// default font map without opening a display or requiring GTK headers.
#define PANGO_API(F) \
    F(void *, pango_cairo_font_map_get_default, (void)) \
    F(void *, pango_font_map_create_context, (void *)) \
    F(void *, pango_font_description_new, (void)) \
    F(void, pango_font_description_set_family, (void *, const char *)) \
    F(void, pango_font_description_set_weight, (void *, int)) \
    F(void, pango_font_description_set_style, (void *, int)) \
    F(void, pango_font_description_set_absolute_size, (void *, double)) \
    F(void, pango_font_description_free, (void *)) \
    F(void *, pango_layout_new, (void *)) \
    F(void, pango_layout_set_font_description, (void *, const void *)) \
    F(void, pango_layout_set_text, (void *, const char *, int)) \
    F(void, pango_layout_get_size, (void *, int *, int *)) \
    F(int, pango_layout_get_baseline, (void *)) \
    F(void, g_object_unref, (void *))

#define DECLARE(ret, name, args) static ret (*name) args;
PANGO_API(DECLARE)

static bool load_pango(void) {
    static bool tried, ready;
    if (tried) return ready;
    tried = true;
    void *lib = dlopen("libpangocairo-1.0.so.0", RTLD_NOW | RTLD_LOCAL);
    if (!lib) return false;
#define LOAD(ret, name, args) if (!(name = dlsym(lib, #name))) { dlclose(lib); return false; }
    PANGO_API(LOAD)
    ready = true;
    return true;
}

static bool measure(textspan_t *span, const char *family, bool bold, bool italic) {
    if (!load_pango()) return false;
    void *map = pango_cairo_font_map_get_default();
    void *context = map ? pango_font_map_create_context(map) : NULL;
    if (!context) return false;
    void *layout = pango_layout_new(context);
    g_object_unref(context);
    if (!layout) return false;
    void *desc = pango_font_description_new();
    pango_font_description_set_family(desc, family);
    if (bold) pango_font_description_set_weight(desc, 700);
    if (italic) pango_font_description_set_style(desc, 2);
    // Measure at a larger absolute size to minimise pixel rounding and
    // remove the influence of the desktop's DPI on point measurements.
    const double units = 1024.0 * 8;
    pango_font_description_set_absolute_size(desc, span->font->size * units);
    pango_layout_set_font_description(layout, desc);
    pango_font_description_free(desc);
    pango_layout_set_text(layout, span->str, -1);
    int width, height;
    pango_layout_get_size(layout, &width, &height);
    span->size.x = width / units;
    span->size.y = height / units;
    span->yoffset_layout = pango_layout_get_baseline(layout) / units;
    g_object_unref(layout);
    return width >= 0 && height > 0;
}
#define METRICS_NAME "Pango"
#endif

static bool native_textlayout(textspan_t *span, char **fontpath) {
    // Preserve historical ASCII-only layouts. Shape an entire mixed span
    // together so kerning, combining characters and contextual forms work.
    const unsigned char *s = (const unsigned char *)span->str;
    while (*s && *s < 128) ++s;
    if (!*s) return false;
    const textfont_t *font = span->font;
    const PostscriptAlias *alias = font->postscript_alias;
    const char *family = alias ? alias->family : font->name;
    bool bold = (font->flags & HTML_BF) || (alias && alias->svg_font_weight);
    bool italic = (font->flags & HTML_IF) || (alias && alias->svg_font_style);
    if (!measure(span, family, bold, italic)) return false;
    span->layout = NULL;
    span->free_layout = NULL;
    span->yoffset_centerline = 0.2 * font->size;
    if (fontpath) *fontpath = METRICS_NAME;
    return true;
}

static gvtextlayout_engine_t engine = {native_textlayout};
static gvplugin_installed_t types[] = {
    {0, "textlayout", 5, &engine, NULL}, {0, NULL, 0, NULL, NULL}
};
static gvplugin_api_t apis[] = {{API_textlayout, types}, {(api_t)0, NULL}};
gvplugin_library_t gvplugin_native_LTX_library = {"native", apis};
