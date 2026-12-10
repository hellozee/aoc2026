const std = @import("std");

const Math = struct {
    action: u8,
    digit: usize,
};

const Swap = struct {
    from: usize,
    to: usize,
};

const Action = union(enum) {
    set: usize,
    math: Math,
    swap: Swap,
    oct: void,
    bksp: void,
};

fn intify(buf: []const u8) usize {
    return std.fmt.parseInt(u8, buf, 10) catch unreachable;
}

fn to_oct(val: usize) usize {
    var result: usize = 0;
    var value = val;
    var place: usize = 1;

    while (value > 0) {
        result += (value % 8) * place;
        value /= 8;
        place *= 10;
    }

    return result;
}

fn to_swap(val: usize, from: usize, to: usize) usize {
    var result: usize = 0;
    var value = val;
    var place: usize = 1;

    while (true) {
        const last = value % 10;
        const digit = if (last == from) to else last;

        result += digit * place;
        value /= 10;

        if (value == 0) break;

        place *= 10;
    }

    return result;
}

fn eval(val: usize, item: Action) usize {
    return switch (item) {
        .set => |v| val * 10 + v,
        .math => |v| if (v.action == '*')
            val * v.digit
        else
            val / v.digit,

        .swap => |v| to_swap(val, v.from, v.to),
        .oct => to_oct(val),
        .bksp => val / 10,
    };
}

const Node = struct {
    val: usize,
    depth: usize,
};

fn bfs(
    actions: []const Action,
    depth_limit: ?usize,
) usize {
    var seen: std.StaticBitSet(10000) = .empty;
    var queue: [10000]Node = undefined;
    var index: usize = 0;
    var end: usize = 1;

    queue[index] = .{ .val = 0, .depth = 0 };
    seen.set(0);

    var total: usize = 0;

    while (index < end) {
        const head = queue[index];

        if (depth_limit) |limit| {
            if (head.depth >= limit) {
                break;
            }
        }

        for (actions) |action| {
            const val = eval(head.val, action);

            if (val > 9999) {
                continue;
            }

            if (seen.isSet(val)) {
                continue;
            }

            seen.set(val);
            queue[end] = .{ .val = val, .depth = head.depth + 1 };
            total += val;
            end += 1;
        }
        index += 1;
    }

    return total;
}

pub fn main(init: std.process.Init) !void {
    const allocator = init.arena.allocator();

    var args = init.minimal.args.iterate();
    _ = args.next().?;

    const filename = args.next() orelse {
        return error.MissingFileName;
    };

    const file = try std.Io.Dir.cwd().readFileAlloc(init.io, filename, allocator, .unlimited);
    const trimmed_file = std.mem.trimEnd(u8, file, "\n");

    var commands = std.mem.tokenizeScalar(u8, trimmed_file, ' ');
    var actions: std.ArrayList(Action) = .empty;

    while (commands.next()) |command| {
        const trimmed = std.mem.trim(u8, command, "[]");
        const action: Action = switch (trimmed[0]) {
            '*', '/' => .{ .math = .{
                .action = trimmed[0],
                .digit = intify(trimmed[1..2]),
            } },

            '0'...'9' => if (trimmed.len > 1) .{ .swap = .{
                .from = intify(trimmed[0..1]),
                .to = intify(trimmed[3..4]),
            } } else .{
                .set = intify(trimmed),
            },

            'o' => .{ .oct = {} },
            'b' => .{ .bksp = {} },
            else => return error.WrongToken,
        };
        try actions.append(allocator, action);
    }

    const part1 = bfs(actions.items, 3);
    const part2 = bfs(actions.items, null);

    var buffer: [128]u8 = undefined;
    try std.Io.File.stdout().writeStreamingAll(
        init.io,
        try std.fmt.bufPrint(&buffer, "part1: {d}\npart2: {d}\n", .{ part1, part2 }),
    );
}

test "basic test" {
    std.testing.log_level = .debug;
    const actions: [6]Action = .{
        .{ .set = 9 },
        .{ .math = .{ .action = '*', .digit = 9 } },
        .{ .math = .{ .action = '/', .digit = 2 } },
        .{ .swap = .{ .from = 1, .to = 9 } },
        .{ .oct = {} },
        .{ .bksp = {} },
    };

    const part1 = bfs(&actions, 3);
    const part2 = bfs(&actions, null);

    try std.testing.expect(part1 == 4268);
    try std.testing.expect(part2 == 35332647);
}
