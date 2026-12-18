#include <ghostty/vt.h>

typedef struct HyprMetal *HyprMetal;
HyprMetal hypr_metal_new(GhosttyTerminal terminal);
void hypr_metal_free(HyprMetal renderer);

// Borrow the completed MTLTexture until the next draw or renderer teardown.
void *hypr_metal_draw(HyprMetal renderer, GhosttyTerminal terminal);
