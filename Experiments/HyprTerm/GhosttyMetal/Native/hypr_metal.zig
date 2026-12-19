const std = @import("std");
const objc = @import("objc");
const render = @import("renderer.zig");
const Config = @import("config.zig").Config;
const font = @import("font/main.zig");
const vt = @import("terminal/c/terminal.zig");
const alloc = std.heap.c_allocator;

const Probe = struct {
    device: *render.Device,
    fonts: font.SharedGridSet,
    renderer: render.Renderer,

    fn create(terminal: *vt.ZigTerminal, dpi: u16, points: u16, family: [:0]const u8, transparent: bool) !*Probe {
        const self = try alloc.create(Probe);
        errdefer alloc.destroy(self);

        self.device = try .init(alloc, .{});
        errdefer self.device.deinit(alloc);
        self.fonts = try .init(alloc);
        errdefer self.fonts.deinit();

        var config: Config = .{
            .@"window-vsync" = false,
            .@"window-colorspace" = .@"display-p3",
            .@"background-opacity" = if (transparent) 0 else 1,
        };
        // The derived font config copies each family into its own arena.
        var families = [_][:0]const u8{family};
        if (family.len > 0) {
            inline for (.{ "font-family", "font-family-bold", "font-family-italic", "font-family-bold-italic" }) |key| {
                @field(config, key).list.items = &families;
            }
        }
        var fonts = try font.SharedGridSet.DerivedConfig.init(alloc, &config);
        defer fonts.deinit();
        _, const grid = try self.fonts.ref(&fonts, .{
            .points = @floatFromInt(points),
            .xdpi = dpi,
            .ydpi = dpi,
        });

        var options = try render.Renderer.DerivedConfig.init(alloc, &config);
        errdefer options.deinit();
        self.renderer = try .init(alloc, .{
            .device = self.device,
            .config = options,
            .font_grid = grid,
            .surface_mailbox = .{},
            .size = dimensions(terminal, grid.cellSize()),
        });
        return self;
    }

    fn dimensions(terminal: *vt.ZigTerminal, cell: render.CellSize) render.Size {
        return .{
            .screen = .{
                .width = cell.width * terminal.cols,
                .height = cell.height * terminal.rows,
            },
            .padding = .{},
            .cell = cell,
        };
    }

    fn draw(self: *Probe, terminal: *vt.ZigTerminal) !?*anyopaque {
        const renderer = &self.renderer;
        const size = dimensions(terminal, renderer.size.cell);
        renderer.api.offscreen = size.screen;
        renderer.setScreenSize(size);
        var mutex: std.Io.Mutex = .init;
        var state: render.State = .{ .terminal = terminal, .mutex = &mutex };
        renderer.api.readback = null;
        try renderer.updateFrame(&state, true);
        try renderer.drawFrame(true);
        return renderer.api.readback;
    }
};

export fn hypr_metal_create_font_surface(
    handle: vt.Terminal,
    dpi: u16,
    points: u16,
    family: [*:0]const u8,
    transparent: bool,
    cell: *render.CellSize,
) ?*Probe {
    const pool = objc.AutoreleasePool.init();
    defer pool.deinit();
    const probe = Probe.create(
        vt.zigTerminal(handle) orelse return null,
        dpi,
        points,
        std.mem.span(family),
        transparent,
    ) catch |err| {
        std.log.err("Metal init: {t}", .{err});
        return null;
    };
    cell.* = probe.renderer.size.cell;
    return probe;
}

export fn hypr_metal_draw(self: *Probe, handle: vt.Terminal) ?*anyopaque {
    const pool = objc.AutoreleasePool.init();
    defer pool.deinit();
    return self.draw(vt.zigTerminal(handle) orelse return null) catch |err| {
        std.log.err("Metal draw: {t}", .{err});
        return null;
    };
}

export fn hypr_metal_free(self: *Probe) void {
    self.renderer.threadExit();
    self.renderer.deinit();
    self.fonts.deinit();
    self.device.deinit(alloc);
    alloc.destroy(self);
}
