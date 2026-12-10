const std = @import("std");

const Graph = std.AutoHashMap(usize, std.ArrayList(usize));

const Reach = struct {
    distance: usize,
    parent: ?usize,
};

const Vec2 = @Vector(2, f64);

const Transform = struct {
    a: f64,
    b: f64,
    c: f64,
    d: f64,
    e: f64,
    f: f64,

    pub fn apply(self: Transform, p: Vec2) Vec2 {
        return .{
            self.a * p[0] + self.b * p[1] + self.c,
            self.d * p[0] + self.e * p[1] + self.f,
        };
    }
};

fn get_transform(
    p: [3]Vec2,
    q: [3]Vec2,
) !Transform {
    const u = p[1] - p[0];
    const v = p[2] - p[0];

    const U = q[1] - q[0];
    const V = q[2] - q[0];

    const det = u[0] * v[1] - u[1] * v[0];

    if (@abs(det) < 1e-12)
        return error.DegeneratePoints;

    const a = (U[0] * v[1] - V[0] * u[1]) / det;
    const b = (V[0] * u[0] - U[0] * v[0]) / det;
    const d = (U[1] * v[1] - V[1] * u[1]) / det;
    const e = (V[1] * u[0] - U[1] * v[0]) / det;

    return .{
        .a = a,
        .b = b,
        .c = q[0][0] - a * p[0][0] - b * p[0][1],
        .d = d,
        .e = e,
        .f = q[0][1] - d * p[0][0] - e * p[0][1],
    };
}

fn bfs(
    allocator: std.mem.Allocator,
    graph: *Graph,
    start: usize,
) !std.AutoHashMap(usize, Reach) {
    var distances: std.AutoHashMap(usize, Reach) = .init(allocator);

    var queue: std.ArrayList(usize) = .empty;
    defer queue.deinit(allocator);

    try queue.append(allocator, start);
    try distances.put(start, .{ .distance = 0, .parent = null });

    var i: usize = 0;

    while (i < queue.items.len) {
        const head = queue.items[i];
        const adjacent = graph.get(head).?;
        const reach = distances.get(head).?;
        for (adjacent.items) |v| {
            if (distances.contains(v)) {
                continue;
            }
            try distances.put(v, .{ .distance = reach.distance + 1, .parent = head });
            try queue.append(allocator, v);
        }
        i += 1;
    }

    return distances;
}

pub fn main(init: std.process.Init) !void {
    const allocator = init.arena.allocator();

    var args = init.minimal.args.iterate();
    _ = args.next().?;

    const filename = args.next() orelse {
        return error.MissingFileName;
    };

    const file = try std.Io.Dir.cwd().readFileAlloc(init.io, filename, allocator, .unlimited);
    var lines = std.mem.tokenizeAny(u8, file, "\n\r");

    var graph: Graph = .init(allocator);
    defer graph.deinit();

    while (lines.next()) |line| {
        const end = std.mem.findScalar(u8, line, '-').?;
        const id = try std.fmt.parseInt(usize, line[0..end], 10);
        if (!graph.contains(id)) {
            try graph.put(id, .empty);
        }

        var connections = std.mem.tokenizeScalar(u8, line[end + 1 ..], ',');
        while (connections.next()) |connection| {
            const node_id = try std.fmt.parseInt(usize, connection, 10);
            if (!graph.contains(node_id)) {
                try graph.put(node_id, .empty);
            }
            try graph.getPtr(node_id).?.append(allocator, id);
            try graph.getPtr(id).?.append(allocator, node_id);
        }
    }

    var itr = graph.iterator();
    var corners: [4]usize = undefined;
    var index: usize = 0;
    while (itr.next()) |entry| {
        const key = entry.key_ptr.*;
        const value = entry.value_ptr.*;
        if (value.items.len == 2) {
            corners[index] = key;
            index += 1;
        }
    }

    const head = corners[0];

    const distances = try bfs(allocator, &graph, head);

    const tail = if (distances.get(corners[1]).?.distance < distances.get(corners[2]).?.distance)
        corners[1]
    else
        corners[2];

    var grid: std.ArrayList(std.ArrayList(usize)) = .empty;
    var seen: std.AutoHashMap(usize, void) = .init(allocator);

    var row_idx: usize = 0;
    try grid.append(allocator, .empty);
    try grid.items[row_idx].append(allocator, tail);
    try seen.put(tail, {});

    var chain = distances.get(tail).?;
    while (chain.parent) |p| {
        try grid.items[row_idx].append(allocator, p);
        chain = distances.get(p).?;
        try seen.put(p, {});
    }

    row_idx += 1;

    while (true) {
        const prev = grid.items[row_idx - 1];
        var row: std.ArrayList(usize) = .empty;
        for (prev.items) |p| {
            const verts = graph.get(p).?;
            for (verts.items) |v| {
                if (seen.contains(v)) {
                    continue;
                }
                try row.append(allocator, v);
                try seen.put(v, {});
            }
        }
        if (row.items.len == 0) {
            break;
        }
        try grid.append(allocator, row);
        row_idx += 1;
    }

    const x = grid.items.len / 2;
    const y = grid.items[0].items.len / 2;
    const middle = grid.items[x].items[y];

    const tofind = [_]usize{ 1, 2, 3, 2026 };
    var old_points: [3]Vec2 = undefined;
    var special: Vec2 = .{ 0, 0 };

    for (grid.items, 0..) |row, i| {
        for (row.items, 0..) |v, j| {
            for (tofind) |f| {
                if (f == v) {
                    const fj: f64 = @floatFromInt(j);
                    const fi: f64 = @floatFromInt(i);
                    if (v != 2026) {
                        old_points[v - 1] = .{ fi, fj };
                    } else {
                        special = .{ fi, fj };
                    }
                }
            }
        }
    }

    const new_points = [_]Vec2{
        .{ 47, 30 },
        .{ 29, 59 },
        .{ 56, 35 },
    };

    const t = try get_transform(old_points, new_points);
    const part2 = t.apply(special);

    var buffer: [128]u8 = undefined;

    try std.Io.File.stdout().writeStreamingAll(
        init.io,
        try std.fmt.bufPrint(&buffer, "part1: {d}\npart2: {any}\n", .{ middle, part2 }),
    );
}
