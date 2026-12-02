const std = @import("std");
const rl = @import("raylib");

const initial_object_count: u32 = 1000;
const ball_radius: f32 = 1.0;
const move_target_change_cooldown_sec:f32 = 7.0;
const screen_width = 800;
const screen_height = 450;
var current_move_method: MoveMethod = MoveMethod.random;
var last_move_target_change_sec_timer: f32 = 0.0;
var object_positions: std.ArrayList(rl.Vector2) = .empty;
var object_move_targets: std.ArrayList(rl.Vector2) = .empty;

const MoveMethod = enum{
    random,
};

pub fn get_random_unsigned_vector2(rand: std.Random, min_x: u32, min_y:u32, max_x:u32, max_y:u32) rl.Vector2{
    const rand_x: u32 = rand.intRangeAtMost(u32, min_x, max_x);
    const rand_y: u32 = rand.intRangeAtMost(u32, min_y, max_y);

    const rand_vec2: rl.Vector2 = rl.Vector2{
        .x = @floatFromInt(rand_x),
        .y = @floatFromInt(rand_y),
    };
    return rand_vec2;
}

pub fn instantiate_object(gpa: std.mem.Allocator, positions: *std.ArrayList(rl.Vector2),move_targets: *std.ArrayList(rl.Vector2), rand: std.Random) anyerror!void {
    const position_vec2: rl.Vector2 = get_random_unsigned_vector2(rand, 0,0, screen_width,screen_height);

    try move_targets.append(gpa, position_vec2);
    try positions.append(gpa, position_vec2);
}

pub fn compute_new_random_move_targets(move_targets: *std.ArrayList(rl.Vector2), rand: std.Random) void{
    for (move_targets.items) |*target| {
        const position_vec2: rl.Vector2 = get_random_unsigned_vector2(rand, 0,0, screen_width,screen_height);
        target.* = position_vec2;
    }
}

pub fn move_object(positions: *std.ArrayList(rl.Vector2), index: usize, target: rl.Vector2, move_max_dist: f32) void{
    const new_pos: rl.Vector2 = positions.items[index].moveTowards(target, move_max_dist);
    positions.items[index] = new_pos;
}
pub fn move_all_objects(positions: *std.ArrayList(rl.Vector2), move_targets: *std.ArrayList(rl.Vector2)) void {
   for(0..object_positions.items.len)|i|{
       move_object(positions, i, move_targets.items[i],1.0);
   }
}

pub fn main(init: std.process.Init) anyerror!void {
    // Initialization
    //--------------------------------------------------------------------------------------

    const allocator = init.gpa;
    defer object_positions.deinit(allocator);
    defer object_move_targets.deinit(allocator);
    last_move_target_change_sec_timer = move_target_change_cooldown_sec;

    var prng: std.Random.DefaultPrng = .init(69);

    const rand = prng.random();

    for (0..initial_object_count) |_| {
        try instantiate_object(allocator, &object_positions, &object_move_targets, rand);
    }

    rl.initWindow(screen_width, screen_height, "raylib-zig [core] example - basic window");

    defer rl.closeWindow(); // Close window and OpenGL context

    rl.setTargetFPS(60); // Set our game to run at 60 frames-per-second
    //--------------------------------------------------------------------------------------

    std.debug.print("Begin game loop...", .{});
    // Main game loop
    //
    while (!rl.windowShouldClose()) { // Detect window close button or ESC key
        //----------------------------------------------------------------------------------
        // TODO: Update your variables here
        //----------------------------------------------------------------------------------

        const delta_time: f32 = rl.getFrameTime();
        last_move_target_change_sec_timer += delta_time;
        const mouse_pos: rl.Vector2 = rl.getMousePosition();

        const char_pressed: i32 = rl.getCharPressed();
        if (char_pressed == 's'){
            try instantiate_object(allocator, &object_positions, &object_move_targets, rand);
        }

        // Draw
        //----------------------------------------------------------------------------------

        rl.beginDrawing();
        defer rl.endDrawing();

        for (object_positions.items) |pos| {
            rl.drawCircleV(pos, ball_radius, .white);
        }

        if (last_move_target_change_sec_timer > move_target_change_cooldown_sec){
            last_move_target_change_sec_timer = 0.0;
            compute_new_random_move_targets(&object_move_targets,rand);
            std.debug.print("Changing move direction", .{});
        }

        // move all objects to new position
        move_all_objects(&object_positions, &object_move_targets);

        var mouse_pos_text_buf: [64]u8 = undefined;
        const mouse_pos_text: [:0]const u8 = try std.mem.printSentinel(&mouse_pos_text_buf, "Mouse pos: ({}, {})", .{ mouse_pos.x, mouse_pos.y }, 0);

        var object_count_text_buf: [64]u8 = undefined;
        const object_count_text: [:0]const u8 = try std.mem.printSentinel(&object_count_text_buf, "Object count: {}", .{object_positions.items.len}, 0);

        rl.drawText(object_count_text, screen_width - 200, screen_height - 20, 20, .sky_blue);
        rl.drawText(mouse_pos_text, 0, screen_height - 20, 20, .sky_blue);
        //----------------------------------------------------------------------------------
    }

}
