const std = @import("std");
const rl = @import("raylib");

const initial_object_count: u32 = 1000;
const ball_radius: f32 = 1.0;
const screen_width = 800;
const screen_height = 450;
var object_positions: std.ArrayList(rl.Vector2) = .empty;

pub fn instantiate_object(gpa: std.mem.Allocator, positions: *std.ArrayList(rl.Vector2), rand: std.Random) anyerror!void {
    const position_x: u32 = rand.intRangeAtMost(u32, 0, screen_width);
    const position_y: u32 = rand.intRangeAtMost(u32, 0, screen_height);

    const position_vec2: rl.Vector2 = rl.Vector2{
        .x = @floatFromInt(position_x),
        .y = @floatFromInt(position_y),
    };
    try positions.*.append(gpa, position_vec2);
}

pub fn main(init: std.process.Init) anyerror!void {
    // Initialization
    //--------------------------------------------------------------------------------------

    const allocator = init.gpa;
    defer object_positions.deinit(allocator);

    var prng: std.Random.DefaultPrng = .init(69);

    const rand = prng.random();

    for (0..initial_object_count) |_| {
        try instantiate_object(allocator, &object_positions, rand);
    }

    rl.initWindow(screen_width, screen_height, "raylib-zig [core] example - basic window");
    defer rl.closeWindow(); // Close window and OpenGL context

    rl.setTargetFPS(60); // Set our game to run at 60 frames-per-second
    //--------------------------------------------------------------------------------------

    std.debug.print("Begin game loop...", .{});
    // Main game loop
    while (!rl.windowShouldClose()) { // Detect window close button or ESC key
        // Update
        //----------------------------------------------------------------------------------
        // TODO: Update your variables here
        //----------------------------------------------------------------------------------
        const mouse_pos: rl.Vector2 = rl.getMousePosition();
        const char_pressed: i32 = rl.getCharPressed();
        if (char_pressed == 's') {
            try instantiate_object(allocator, &object_positions, rand);
        }

        // Draw
        //----------------------------------------------------------------------------------
        rl.beginDrawing();
        defer rl.endDrawing();

        rl.clearBackground(.black);
        for (object_positions.items) |pos| {
            rl.drawCircleV(pos, ball_radius, .white);
        }

        var mouse_pos_text_buf: [64]u8 = undefined;
        const mouse_pos_text: [:0]const u8 = try std.mem.printSentinel(&mouse_pos_text_buf, "Mouse pos: ({}, {})", .{ mouse_pos.x, mouse_pos.y }, 0);

        var object_count_text_buf: [64]u8 = undefined;
        const object_count_text: [:0]const u8 = try std.mem.printSentinel(&object_count_text_buf, "Object count: {}", .{object_positions.items.len}, 0);

        rl.drawText(object_count_text, screen_width - 200, screen_height - 20, 20, .sky_blue);
        rl.drawText(mouse_pos_text, 0, screen_height - 20, 20, .sky_blue);

        //----------------------------------------------------------------------------------
    }
}
