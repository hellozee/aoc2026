const std = @import("std");

const Grid = std.ArrayList([]u8);

pub fn main(init: std.process.Init) !void {
    const allocator = init.arena.allocator();
    var args = init.minimal.args.iterate();
    _ = args.skip();
    const filename = args.next().?;

    const file = try std.Io.Dir.cwd().readFileAlloc(init.io, filename, allocator, .unlimited);

    var regions = std.mem.tokenizeSequence(u8, file, "\n\n");
    var grids: std.ArrayList(Grid) = .empty;

    while (regions.next()) |region| {
        var lines = std.mem.tokenizeScalar(u8, region, '\n');
        var grid: Grid = .empty;
        while (lines.next()) |line| {
            try grid.append(allocator, @constCast(line));
        }

        try grids.append(allocator, grid);
    }

    var part1: usize = 1;
    var part2: usize = 1;
    for (grids.items) |grid| {
        var robots: std.AutoHashMap(Pair, Details) = .init(allocator);
        defer robots.deinit();

        var total: usize = 0;
        for (grid.items, 0..) |row, i| {
            for (row, 0..) |char, j| {
                if (char == '@') {
                    const ni: isize = @intCast(i);
                    const nj: isize = @intCast(j);
                    var result: Pair = undefined;
                    const p: Pair = .{ ni, nj };
                    total += try bfs(grid.items, p, allocator, &result);
                    try robots.put(p, .{ .goal = result, .precomputed = undefined });
                }
            }
        }

        var robot_itr = robots.iterator();
        while (robot_itr.next()) |entry| {
            entry.value_ptr.precomputed = .init(allocator);
            try precompute(grid.items, allocator, entry.value_ptr);
        }

        part2 *= try astar(grid.items, &robots, allocator);

        part1 *= total;
    }

    var buffer: [1024]u8 = undefined;
    try std.Io.File.stdout().writeStreamingAll(
        init.io,
        try std.fmt.bufPrint(&buffer, "part1 : {d}\npart2 : {d}", .{ part1, part2 }),
    );
}

const Pair = @Vector(2, isize);
const Distances = std.AutoHashMap(Pair, usize);
const Details = struct {
    precomputed: Distances,
    goal: Pair,
};

fn bfs(grid: [][]u8, point: Pair, allocator: std.mem.Allocator, result: *Pair) !usize {
    var queue: std.Deque(Pair) = .empty;
    defer queue.deinit(allocator);

    var visited: Distances = .init(allocator);
    defer visited.deinit();

    try queue.pushBack(allocator, point);
    try visited.put(point, 0);

    while (queue.popFront()) |head| {
        const d = visited.get(head).?;
        for ([_]Pair{ .{ -1, 0 }, .{ 1, 0 }, .{ 0, -1 }, .{ 0, 1 } }) |delta| {
            const p = head + delta;
            const ni: usize = @intCast(p[0]);
            const nj: usize = @intCast(p[1]);
            const char = grid[ni][nj];

            if (char == 'S') {
                result.* = p;
                return d + 1;
            }

            if (char == '.' and !visited.contains(p)) {
                try queue.pushBack(allocator, p);
                try visited.put(p, d + 1);
            }
        }
    }

    return error.NoPathFound;
}

fn precompute(grid: [][]u8, allocator: std.mem.Allocator, details: *Details) !void {
    var queue: std.Deque(Pair) = .empty;
    defer queue.deinit(allocator);

    try queue.pushBack(allocator, details.goal);
    try details.precomputed.put(details.goal, 0);

    while (queue.popFront()) |head| {
        const d = details.precomputed.get(head).?;
        for ([_]Pair{ .{ -1, 0 }, .{ 1, 0 }, .{ 0, -1 }, .{ 0, 1 } }) |delta| {
            const p = head + delta;
            const ni: usize = @intCast(p[0]);
            const nj: usize = @intCast(p[1]);
            const char = grid[ni][nj];

            if (char != '#' and !details.precomputed.contains(p)) {
                try queue.pushBack(allocator, p);
                try details.precomputed.put(p, d + 1);
            }
        }
    }
}

const State = struct {
    positions: []const Pair,
    moves: usize,
    priority: usize,

    fn order(_: void, a: State, b: State) std.math.Order {
        if (a.priority == b.priority) {
            return std.math.order(b.moves, a.moves);
        }
        return std.math.order(a.priority, b.priority);
    }
};

fn astar(grid: [][]u8, robots: *std.AutoHashMap(Pair, Details), allocator: std.mem.Allocator) !usize {
    const start = try allocator.alloc(Pair, robots.count());
    defer allocator.free(start);

    const details = try allocator.alloc(*const Details, robots.count());
    defer allocator.free(details);

    var robot_itr = robots.iterator();
    var remaining: usize = 0;
    for (start, details) |*position, *robot| {
        const entry = robot_itr.next().?;
        position.* = entry.key_ptr.*;
        robot.* = entry.value_ptr;
        remaining = @max(remaining, entry.value_ptr.precomputed.get(position.*).?);
    }

    var queue: std.PriorityQueue(State, void, State.order) = .empty;
    defer queue.deinit(allocator);

    var best: std.StringHashMap(usize) = .init(allocator);
    defer best.deinit();

    try best.put(std.mem.sliceAsBytes(start), 0);
    try queue.push(allocator, .{ .positions = start, .moves = 0, .priority = remaining });

    const next = try allocator.alloc(Pair, robots.count());
    defer allocator.free(next);

    while (queue.pop()) |state| {
        if (state.moves != best.get(std.mem.sliceAsBytes(state.positions)).?) {
            continue;
        }

        if (state.priority == state.moves) {
            return state.moves;
        }

        const moves = state.moves + 1;
        for ([_]Pair{ .{ -1, 0 }, .{ 1, 0 }, .{ 0, -1 }, .{ 0, 1 } }) |delta| {
            remaining = 0;
            for (state.positions, details, next) |position, robot, *dest| {
                const p = position + delta;
                dest.* = if (grid[@intCast(p[0])][@intCast(p[1])] == '#') position else p;
                remaining = @max(remaining, robot.precomputed.get(dest.*).?);
            }

            const entry = try best.getOrPut(std.mem.sliceAsBytes(next));
            if (entry.found_existing and entry.value_ptr.* <= moves) {
                continue;
            }
            const positions = try allocator.dupe(Pair, next);
            entry.key_ptr.* = std.mem.sliceAsBytes(positions);
            entry.value_ptr.* = moves;
            try queue.push(allocator, .{ .positions = positions, .moves = moves, .priority = moves + remaining });
        }
    }
    return error.NoPathFound;
}
