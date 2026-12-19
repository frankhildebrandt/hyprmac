#include <ghostty/vt.h>
#include <stdbool.h>

typedef struct HyprMetal *HyprMetal;
typedef struct { uint32_t width, height; } HyprCell;
HyprMetal hypr_metal_create_surface(GhosttyTerminal terminal, uint16_t dpi,
                                    bool transparent, HyprCell *cell);
void hypr_metal_free(HyprMetal renderer);

// Borrow the completed MTLTexture until the next draw or renderer teardown.
void *hypr_metal_draw(HyprMetal renderer, GhosttyTerminal terminal);
