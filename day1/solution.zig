const std = @import("std");

const Pair = struct {
    id: i64,
    count: usize,

    fn descending(_: void, a: Pair, b: Pair) bool {
        return a.count > b.count;
    }
};

fn product(pairs: []const Pair) i128 {
    var result: i128 = 1;
    for (pairs) |pair| {
        result *= pair.id;
    }

    return result;
}

pub fn main(init: std.process.Init) !void {
    const allocator = init.arena.allocator();
    const file = try std.Io.Dir.cwd().readFileAlloc(
        init.io,
        "input",
        allocator,
        .unlimited,
    );

    var lines = std.mem.tokenizeAny(u8, file, "\n");

    var frequencies: std.AutoHashMap(i64, usize) = .init(allocator);

    while (lines.next()) |value| {
        const key = try std.fmt.parseInt(i32, value, 10);
        const entry = try frequencies.getOrPut(key);
        if (!entry.found_existing) {
            entry.value_ptr.* = 0;
        }
        entry.value_ptr.* += 1;
    }

    const count = frequencies.count();
    const pairs = try allocator.alloc(Pair, count);

    var entries = frequencies.iterator();
    for (pairs) |*p| {
        const entry = entries.next().?;
        p.* = .{
            .id = entry.key_ptr.*,
            .count = entry.value_ptr.*,
        };
    }

    std.mem.sort(Pair, pairs, {}, Pair.descending);

    std.log.debug("part1: {d}", .{product(pairs[0..3])});
    std.log.debug("part2: {d}", .{product(pairs[count - 3 ..])});
}
