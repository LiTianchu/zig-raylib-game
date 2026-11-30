const std = @import("std");
const rl = @import("raylib");

const object_count: u32 = 2000;
const ball_radius: f32 = 5.0;
var object_positions: std.ArrayList(rl.Vector2) = .empty;

pub fn main(init: std.process.Init) anyerror!void {
    // Initialization
    //--------------------------------------------------------------------------------------
    const screen_width = 800;
    const screen_height = 450;

    const allocator = init.gpa;
    defer object_positions.deinit(allocator);

    var prng: std.Random.DefaultPrng = .init(69);

    const rand = prng.random();

    for (0..object_count) |_| {
        const position_x: u32 = rand.intRangeAtMost(u32, 0, screen_width);
        const position_y: u32 = rand.intRangeAtMost(u32, 0, screen_height);

        const position_vec2: rl.Vector2 = rl.Vector2{
            .x = @floatFromInt(position_x),
            .y = @floatFromInt(position_y),
        };
        try object_positions.append(allocator, position_vec2);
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

        // Draw
        //----------------------------------------------------------------------------------
        rl.beginDrawing();
        for (object_positions.items) |pos| {
            rl.drawCircleV(pos, ball_radius, .maroon);
        }

        defer rl.endDrawing();

        rl.clearBackground(.white);

        rl.drawText("Congrats! You created your first window!", 190, 200, 20, .light_gray);
        //----------------------------------------------------------------------------------
    }
}
