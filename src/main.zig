const std = @import("std");
const rl = @import("raylib");
const QuadTree = @import("quad_tree.zig").QuadTree;
const Entity = @import("entity.zig").Entity;

const initial_object_count: u32 = 2000;
const ball_radius: f32 = 2.0;
const move_speed: f32 = 2.0;
const move_target_change_cd_sec: f32 = 7.0;
const move_target_change_cd_variation: f32 = 3.0;
const screen_width = 1280;
const screen_height = 800;
const quad_tree_capacity: u32 = 8;
const quad_tree_initial_depth: u32 = 0;
const quad_tree_max_depth: u32 = 8;
const show_quad_tree_visual: bool = true;
const quad_tree_bbox_visual_thickness: f32 = 0.5;
const quad_tree_bbox_visual_color: rl.Color = rl.Color.init(227, 141, 213, 255);

var current_move_method: MoveMethod = MoveMethod.random;
var time_elapsed_since_start: f32 = 0.0;
var object_entities: std.ArrayList(Entity) = .empty;
var object_positions: std.ArrayList(rl.Vector2) = .empty;
var object_move_targets: std.ArrayList(rl.Vector2) = .empty;
var object_next_move_sec: std.ArrayList(f32) = .empty;

const MoveMethod = enum {
    random,
};

pub fn is_position_at_world_edge(pos: rl.Vector2) bool {
    return pos.x <= 0 + (ball_radius / 2.0) or
        pos.x >= screen_width - (ball_radius / 2.0) or
        pos.y <= 0 + (ball_radius / 2.0) or
        pos.y >= screen_height - (ball_radius / 2.0);
}

pub fn get_random_unsigned_vector2(rand: std.Random, min_x: u32, min_y: u32, max_x: u32, max_y: u32) rl.Vector2 {
    const rand_x: u32 = rand.intRangeAtMost(u32, min_x, max_x);
    const rand_y: u32 = rand.intRangeAtMost(u32, min_y, max_y);

    const rand_vec2: rl.Vector2 = rl.Vector2{
        .x = @floatFromInt(rand_x),
        .y = @floatFromInt(rand_y),
    };
    return rand_vec2;
}

pub fn instantiate_object(gpa: std.mem.Allocator, entity_id: usize, entities: *std.ArrayList(Entity), positions: *std.ArrayList(rl.Vector2), move_targets: *std.ArrayList(rl.Vector2), next_move_sec: *std.ArrayList(f32), rand: std.Random) anyerror!void {
    const position_vec2: rl.Vector2 = get_random_unsigned_vector2(rand, 0, 0, screen_width, screen_height);

    try entities.append(gpa, Entity.init(entity_id));
    try move_targets.append(gpa, position_vec2);
    try positions.append(gpa, position_vec2);
    try next_move_sec.append(gpa, 0.0);
}

pub fn process_object_move_random(positions: *std.ArrayList(rl.Vector2), move_targets: *std.ArrayList(rl.Vector2), next_move_sec: *std.ArrayList(f32), rand: std.Random) void {
    for (0..move_targets.items.len) |i| {
        if (next_move_sec.items[i] < time_elapsed_since_start or
            is_position_at_world_edge(positions.items[i]) or
            positions.items[i].distanceSqr(move_targets.items[i]) < 1e-5)
        {
            const position_vec2: rl.Vector2 = get_random_unsigned_vector2(rand, 0, 0, screen_width, screen_height);
            move_targets.items[i] = position_vec2;
            next_move_sec.items[i] = time_elapsed_since_start +
                ((move_target_change_cd_sec - move_target_change_cd_variation) +
                    move_target_change_cd_variation * rand.float(f32));
        }

        move_object(positions, i, move_targets.items[i], move_speed);
    }
}

pub fn move_object(positions: *std.ArrayList(rl.Vector2), index: usize, target: rl.Vector2, move_max_dist: f32) void {
    const new_pos: rl.Vector2 = positions.items[index].moveTowards(target, move_max_dist);
    positions.items[index] = new_pos;
}

pub fn draw_quad_tree_visual(allocator: std.mem.Allocator, quad_tree: QuadTree(Entity)) anyerror!void {
    var boxes: std.ArrayList(rl.Rectangle) = .empty;
    defer boxes.deinit(allocator);
    try quad_tree.get_all_boxes(allocator, &boxes);

    // Start Draw boxes
    for (boxes.items) |box| {
        rl.drawRectangleLinesEx(box, quad_tree_bbox_visual_thickness, quad_tree_bbox_visual_color);
    }
    // End draw boxes

    const curr_highest_depth: usize = quad_tree.tree_height;
    const curr_num_boxes: usize = boxes.items.len;

    var depth_text_buf: [64]u8 = undefined;
    const depth_text: [:0]const u8 = try std.mem.printSentinel(&depth_text_buf, "Highest Quad Tree Depth: {}", .{curr_highest_depth}, 0);

    var num_boxes_text_buf: [64]u8 = undefined;
    const num_boxes_text: [:0]const u8 = try std.mem.printSentinel(&num_boxes_text_buf, "Quad Tree Nodes: {}", .{curr_num_boxes}, 0);

    rl.drawText(depth_text, screen_width - 300, 20, 20, .sky_blue);
    rl.drawText(num_boxes_text, screen_width - 300, 40, 20, .sky_blue);
}

pub fn main(init: std.process.Init) anyerror!void {
    // Initialization
    //--------------------------------------------------------------------------------------
    const allocator = init.gpa;
    defer object_entities.deinit(allocator);
    defer object_positions.deinit(allocator);
    defer object_move_targets.deinit(allocator);
    defer object_next_move_sec.deinit(allocator);
    var quad_tree = QuadTree(Entity).init(allocator, rl.Vector2.init(0, 0), rl.Vector2.init(@floatFromInt(screen_width), @floatFromInt(screen_height)), quad_tree_capacity, quad_tree_initial_depth, quad_tree_max_depth);
    defer quad_tree.deinit() catch {};

    var prng: std.Random.DefaultPrng = .init(69);

    const rand = prng.random();

    for (0..initial_object_count) |i| {
        try instantiate_object(allocator, i, &object_entities, &object_positions, &object_move_targets, &object_next_move_sec, rand);
    }

    for (0..object_positions.items.len) |i| {
        quad_tree.insert(object_positions.items[i], Entity.init(i)) catch |err| {
            std.debug.print("Item position insert failed: {}\n err:{}", .{ object_positions.items[i], err });
        };
    }

    rl.setConfigFlags(.{
        .window_transparent = true,
        .window_undecorated = true,
        .window_topmost = true,
        .window_mouse_passthrough = true,
    });

    rl.initWindow(screen_width, screen_height, "raylib-zig [core] example - basic window");

    defer rl.closeWindow(); // Close window and OpenGL context

    const monitor = rl.getCurrentMonitor();
    const monitor_pos = rl.getMonitorPosition(monitor);
    rl.setWindowPosition(@intFromFloat(monitor_pos.x), @intFromFloat(monitor_pos.y));
    rl.setWindowSize(screen_width, screen_height);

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
        time_elapsed_since_start += delta_time;
        const mouse_pos: rl.Vector2 = rl.getMousePosition();

        const char_pressed: i32 = rl.getCharPressed();
        if (char_pressed == 's') {
            try instantiate_object(allocator, object_entities.items.len, &object_entities, &object_positions, &object_move_targets, &object_next_move_sec, rand);
        }

        // TODO: Optimize this
        try quad_tree.refresh(&object_entities, &object_positions);

        // Draw
        //----------------------------------------------------------------------------------

        rl.beginDrawing();
        defer rl.endDrawing();

        rl.clearBackground(.blank);
        for (object_positions.items) |pos| {
            rl.drawCircleV(pos, ball_radius, .white);
        }

        switch (current_move_method) {
            .random => {
                process_object_move_random(&object_positions, &object_move_targets, &object_next_move_sec, rand);
            },
        }

        if (show_quad_tree_visual) {
            try draw_quad_tree_visual(allocator, quad_tree);
        }

        var mouse_pos_text_buf: [64]u8 = undefined;
        const mouse_pos_text: [:0]const u8 = try std.mem.printSentinel(&mouse_pos_text_buf, "Mouse pos: ({}, {})", .{ mouse_pos.x, mouse_pos.y }, 0);

        var object_count_text_buf: [64]u8 = undefined;
        const object_count_text: [:0]const u8 = try std.mem.printSentinel(&object_count_text_buf, "Object count: {}", .{object_positions.items.len}, 0);

        rl.drawText(object_count_text, screen_width - 200, screen_height - 40, 20, .sky_blue);
        rl.drawText(mouse_pos_text, 30, screen_height - 40, 20, .sky_blue);
        rl.drawFPS((screen_width / 2) - 30, 20);
        //----------------------------------------------------------------------------------
    }
}
