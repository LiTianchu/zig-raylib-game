const std = @import("std");
const rl = @import("raylib");
const Entity = @import("entity.zig").Entity;

fn QuadTreeItem(comptime T: type) type {
    return struct {
        const Self = @This();
        position: rl.Vector2,
        item: T,

        pub fn init(position: rl.Vector2, item: T) Self {
            return .{ .position = position, .item = item };
        }
    };
}

const SpacialError = error{
    PositionNotInBoundary,
};

pub fn QuadTree(comptime T: type) type {
    return struct {
        const Self = @This();

        // bounding box area
        position: rl.Vector2,
        size: rl.Vector2,

        capacity: u32,
        curr_depth: u32,
        max_depth: u32,
        tree_height: u32,

        items: std.ArrayList(QuadTreeItem(T)),
        children: std.ArrayList(Self),

        allocator: std.mem.Allocator,

        pub fn init(allocator: std.mem.Allocator, position: rl.Vector2, size: rl.Vector2, capacity: u32, curr_depth: u32, max_depth: u32) Self {
            return .{ .allocator = allocator, .position = position, .size = size, .capacity = capacity, .curr_depth = curr_depth, .max_depth = max_depth, .tree_height = curr_depth, .items = .empty, .children = .empty };
        }

        pub fn deinit(self: *Self) anyerror!void {
            for (self.children.items) |*child| {
                try child.deinit();
            }
            self.children.deinit(self.allocator);
            self.items.deinit(self.allocator);
        }

        pub fn insert(self: *Self, item_position: rl.Vector2, item: T) anyerror!void {
            if (!is_position_in_bbox(self, item_position)) {
                return SpacialError.PositionNotInBoundary;
            }

            if (self.children.items.len == 0) {
                if (self.items.items.len < self.capacity or self.curr_depth >= self.max_depth) {
                    // capacity not filled or if already at max depth, add new item
                    try self.items.append(self.allocator, QuadTreeItem(T).init(item_position, item));
                    return;
                }
                try self.split();
            }

            try self.children.items[self.child_index(item_position)].insert(item_position, item);

            for (0..4) |i| {
                if (self.tree_height < self.children.items[i].tree_height) {
                    self.tree_height = self.children.items[i].tree_height;
                }
            }
            return;
        }

        fn is_position_in_bbox(self: *const Self, item_position: rl.Vector2) bool {
            // std.debug.print("Item pos: {}, box pos: {}, box size: {}", .{ item_position, self.position, self.size });
            return item_position.x >= self.position.x and item_position.x <= self.position.x + self.size.x and item_position.y >= self.position.y and item_position.y <= self.position.y + self.size.y;
        }

        fn split(self: *Self) !void {
            const hw: f32 = self.size.x / 2.0;
            const hh: f32 = self.size.y / 2.0;

            // Top Left
            const top_left: Self = Self.init(self.allocator, rl.Vector2.init(self.position.x, self.position.y), rl.Vector2.init(hw, hh), self.capacity, self.curr_depth + 1, self.max_depth);

            // Top Right
            const top_right: Self = Self.init(self.allocator, rl.Vector2.init(self.position.x + hw, self.position.y), rl.Vector2.init(hw, hh), self.capacity, self.curr_depth + 1, self.max_depth);

            // Bottom Left
            const bottom_left: Self = Self.init(self.allocator, rl.Vector2.init(self.position.x, self.position.y + hh), rl.Vector2.init(hw, hh), self.capacity, self.curr_depth + 1, self.max_depth);

            // Bottom Right
            const bottom_right: Self = Self.init(self.allocator, rl.Vector2.init(self.position.x + hw, self.position.y + hh), rl.Vector2.init(hw, hh), self.capacity, self.curr_depth + 1, self.max_depth);

            try self.children.append(self.allocator, top_left);
            try self.children.append(self.allocator, top_right);
            try self.children.append(self.allocator, bottom_left);
            try self.children.append(self.allocator, bottom_right);

            for (self.items.items) |item| {
                const index: u8 = self.child_index(item.position);
                try self.children.items[index].insert(item.position, item.item);
            }

            self.items.deinit(self.allocator);
            self.items = .empty;
        }

        fn child_index(self: *const Self, child_position: rl.Vector2) u8 {
            const left: u8 = (if (child_position.x >= self.position.x + self.size.x / 2.0) 1 else 0);
            const right: u8 = (if (child_position.y >= self.position.y + self.size.y / 2.0) 2 else 0);
            return left | right;
        }

        pub fn query(
            self: *const Self,
            allocator: std.mem.Allocator,
            query_position: rl.Vector2,
            query_box_size: rl.Vector2,
            out: *std.ArrayList(T),
        ) void {
            // skip this node if it does not overlap with the query box
            if (self.position.x > query_position.x + query_box_size.x or
                query_position.x > self.position.x + self.size.x or
                self.position.y > query_position.y + query_box_size.y or
                query_position.y > self.position.y + self.size.y)
            {
                return;
            }

            for (self.items.items) |item| {
                if (item.position.x >= query_position.x and
                    item.position.x < query_position.x + query_box_size.x and
                    item.position.y >= query_position.y and
                    item.position.y < query_position.y + query_box_size.y)
                {
                    out.append(allocator, item);
                }
            }

            if (self.children.items.len != 0) {
                for (self.children) |child| {
                    child.query(allocator, query_position, query_box_size, out);
                }
            }
        }

        fn clear(self: *Self) !void {
            for (self.children.items) |*child| {
                try child.deinit();
            }

            self.children.clearAndFree(self.allocator);
            self.items.clearRetainingCapacity();
        }

        pub fn refresh(self: *Self, entities: *const std.ArrayList(T), positions: *const std.ArrayList(rl.Vector2)) !void {
            try self.clear();

            for (entities.items, positions.items) |e, p| {
                try self.insert(p, e);
            }
        }

        pub fn get_all_boxes(
            self: *const Self,
            allocator: std.mem.Allocator,
            out: *std.ArrayList(rl.Rectangle),
        ) std.mem.Allocator.Error!void {
            const rect: rl.Rectangle = rl.Rectangle.init(self.position.x, self.position.y, self.size.x, self.size.y);
            try out.append(
                allocator,
                rect,
            );
            for (self.children.items) |child| {
                try child.get_all_boxes(allocator, out);
            }
        }
    };
}
