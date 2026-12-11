const std = @import("std");

const Operand = union(enum) {
    acc,
    int: i64,
};

const Operator = enum {
    add,
    sub,
};

const Comparison = enum {
    lt,
    gt,
};

const Condition = struct {
    cmp: Comparison,
    rhs: i64,
};

const Expr = struct {
    lhs: Operand,
    op: Operator,
    rhs: Operand,
    condition: ?Condition = null,
};

fn parse_operand(token: []const u8) !Operand {
    if (std.mem.eql(u8, token, "acc")) {
        return .acc;
    }

    return .{
        .int = try std.fmt.parseInt(i64, token, 10),
    };
}

fn parse_condition(tokens: *std.mem.TokenIterator(u8, .scalar)) !?Condition {
    if (tokens.peek() == null) {
        return null;
    }

    _ = tokens.next().?; // if
    _ = tokens.next().?; // acc
    const cmp: Comparison = switch (tokens.next().?[0]) {
        '<' => .lt,
        '>' => .gt,
        else => unreachable,
    };

    const rhs = try std.fmt.parseInt(i64, tokens.next().?, 10);

    return .{
        .cmp = cmp,
        .rhs = rhs,
    };
}

pub fn parse(line: []const u8) !Expr {
    var tokens = std.mem.tokenizeScalar(u8, line, ' ');

    _ = tokens.next().?; // acc
    _ = tokens.next().?; // =

    const lhs = try parse_operand(tokens.next().?);
    const op: Operator = switch (tokens.next().?[0]) {
        '+' => .add,
        '-' => .sub,
        else => unreachable,
    };
    const rhs = try parse_operand(tokens.next().?);

    const condition = try parse_condition(&tokens);

    return .{
        .lhs = lhs,
        .op = op,
        .rhs = rhs,
        .condition = condition,
    };
}

pub fn main(init: std.process.Init) !void {
    const allocator = init.arena.allocator();
    var args = init.minimal.args.iterate();
    _ = args.skip();
    const filename = args.next().?;

    const file = try std.Io.Dir.cwd().readFileAlloc(init.io, filename, allocator, .unlimited);

    var lines = std.mem.tokenizeScalar(u8, file, '\n');
    var part1: i64 = 2026;

    var expressions: std.ArrayList(Expr) = .empty;
    defer expressions.deinit(allocator);

    while (lines.next()) |line| {
        const expr = try parse(line);
        part1 = eval(expr, part1);
        try expressions.append(allocator, expr);
    }

    const last = expressions.items.len - 1;

    var ps: std.ArrayList(Vec2i) = .empty;
    defer ps.deinit(allocator);

    var new_ps: std.ArrayList(Vec2i) = .empty;
    defer new_ps.deinit(allocator);

    try ps.append(allocator, .{ 2026, 2026 });

    for (0..last + 1) |i| {
        const e = expressions.items[last - i];

        new_ps.clearRetainingCapacity();

        for (ps.items) |p| {
            var pn = inverse_interval(e, p);
            if (e.condition) |c| {
                // trimming the intervals
                var skipped = p;
                switch (c.cmp) {
                    .gt => {
                        pn[0] = @max(pn[0], c.rhs + 1);
                        skipped[1] = @min(skipped[1], c.rhs);
                    },
                    .lt => {
                        pn[1] = @min(pn[1], c.rhs - 1);
                        skipped[0] = @max(skipped[0], c.rhs);
                    },
                }

                if (pn[0] <= pn[1]) {
                    try new_ps.append(allocator, pn);
                }

                if (skipped[0] <= skipped[1]) {
                    try new_ps.append(allocator, skipped);
                }
            } else {
                try new_ps.append(allocator, pn);
            }
        }
        merge_intervals(&new_ps);

        std.mem.swap(std.ArrayList(Vec2i), &ps, &new_ps);
    }

    var part2: i128 = 0;

    for (ps.items) |p| {
        part2 += @as(i128, p[1]) - @as(i128, p[0]) + 1;
    }

    var buffer: [1024]u8 = undefined;

    try std.Io.File.stdout().writeStreamingAll(
        init.io,
        try std.fmt.bufPrint(&buffer, "part1: {d}\npart2: {d}\n", .{ part1, part2 }),
    );
}

fn eval(expr: Expr, acc: i64) i64 {
    if (expr.condition) |cond| {
        const cont = switch (cond.cmp) {
            .gt => acc > cond.rhs,
            .lt => acc < cond.rhs,
        };

        if (!cont) {
            return acc;
        }
    }

    const lhs = switch (expr.lhs) {
        .acc => acc,
        .int => |v| v,
    };

    const rhs = switch (expr.rhs) {
        .acc => acc,
        .int => |v| v,
    };

    return switch (expr.op) {
        .add => lhs + rhs,
        .sub => lhs - rhs,
    };
}

fn inverse(self: Expr, y: i64) i64 {
    return switch (self.op) {
        .add => switch (self.lhs) {
            .acc => y - self.rhs.int,
            .int => |n| y - n,
        },
        .sub => switch (self.lhs) {
            .acc => y + self.rhs.int,
            .int => |n| n - y,
        },
    };
}

const Vec2i = @Vector(2, i64);

fn inverse_interval(e: Expr, p: Vec2i) Vec2i {
    const a = inverse(e, p[0]);
    const b = inverse(e, p[1]);

    return .{ @min(a, b), @max(a, b) };
}

fn less_than(_: void, a: Vec2i, b: Vec2i) bool {
    return a[0] < b[0];
}

fn merge_intervals(ps: *std.ArrayList(Vec2i)) void {
    if (ps.items.len == 0) return;

    std.mem.sort(Vec2i, ps.items, {}, less_than);

    var write: usize = 0;

    for (ps.items[1..]) |next| {
        const current = &ps.items[write];

        if (next[0] <= current[1] +| 1) {
            current[1] = @max(current[1], next[1]);
        } else {
            write += 1;
            ps.items[write] = next;
        }
    }

    ps.items.len = write + 1;
}
