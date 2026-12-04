const rl = @import("raylib");

pub const Entity = struct {
    const Self = @This();
    id: usize,

    pub fn init(id: usize) Self {
        return .{
            .id = id,
        };
    }
};
