const std = @import("std");

const pattern = "roygbv";
const cycle = pattern.len;

fn forward_distance(current: usize, next: usize) usize {
    const delta = (next + cycle - current) % cycle;
    return if (delta == 0) cycle else delta;
}

pub fn main(init: std.process.Init) !void {
    const allocator = init.arena.allocator();
    const file = try std.Io.Dir.cwd().readFileAlloc(
        init.io,
        "input",
        allocator,
        .unlimited,
    );

    var counts: [cycle]usize = @splat(0);
    var current: usize = 0;
    var distance: usize = 0;

    for (file) |waypoint| {
        switch (waypoint) {
            '\n', '\r' => continue,
            else => {},
        }
        const next = std.mem.findScalar(u8, pattern, waypoint) orelse {
            std.log.debug("what? {c}, {d}, {s}", .{ waypoint, current, pattern });
            return error.NotPossible;
        };

        distance += forward_distance(current, next);
        current = next;
        counts[next] += 1;
    }

    var max_possible: usize = 0;
    var prev: ?usize = null;

    for (0..cycle) |i| {
        const pos = (cycle - i) % cycle;
        const count = counts[pos];

        if (count == 0) {
            continue;
        }

        max_possible += count * cycle;

        if (prev) |last| {
            max_possible -= cycle;
            max_possible += forward_distance(last, pos);
        }

        prev = pos;
    }

    std.log.debug("part1: {d}", .{distance});
    std.log.debug("part2: {d}", .{max_possible});
}
