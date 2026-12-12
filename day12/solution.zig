const std = @import("std");

const Grid = std.ArrayList([]u8);

pub fn main(init: std.process.Init) !void {
    const allocator = init.arena.allocator();
    var args = init.minimal.args.iterate();
    _ = args.skip();
    const filename = args.next().?;

    const file = try std.Io.Dir.cwd().readFileAlloc(init.io, filename, allocator, .unlimited);

    var recursive: std.AutoHashMap(u8, Grid) = .init(allocator);
    var mundane: std.AutoHashMap(u8, Grid) = .init(allocator);

    try parse(file, &recursive, &mundane, allocator);
    var mundane_links: std.AutoHashMap(u8, RoomLinks) = .init(allocator);
    var m_itr = mundane.iterator();
    while (m_itr.next()) |entry| {
        const t = entry.key_ptr.*;
        std.log.debug("table {c}", .{t});
        var links: RoomLinks = .init(allocator);
        try find_links(entry.value_ptr, &links, allocator);

        try mundane_links.put(t, links);
    }

    const l = recursive.get('T').?.items.len;

    const result = try find(l, 8, recursive, mundane_links, allocator);

    var buffer: [1024]u8 = undefined;

    try std.Io.File.stdout().writeStreamingAll(
        init.io,
        try std.fmt.bufPrint(&buffer, "result: {d}\n", .{result}),
    );
}

fn parse(
    file: []const u8,
    recursive: *std.AutoHashMap(u8, Grid),
    mundane: *std.AutoHashMap(u8, Grid),
    allocator: std.mem.Allocator,
) !void {
    var rooms = std.mem.tokenizeSequence(u8, file, "\n\n\n");

    while (rooms.next()) |room| {
        var blocks = std.mem.tokenizeSequence(u8, room, "\n\n");
        const room_label = blocks.next().?[6];

        var recursive_lines = std.mem.tokenizeScalar(u8, blocks.next().?, '\n');
        var recursive_grid: Grid = .empty;
        while (recursive_lines.next()) |line| {
            try recursive_grid.append(allocator, @constCast(line));
        }

        var mundane_lines = std.mem.tokenizeScalar(u8, blocks.next().?, '\n');
        var mundane_grid: Grid = .empty;
        while (mundane_lines.next()) |line| {
            try mundane_grid.append(allocator, @constCast(line));
        }

        try recursive.put(room_label, recursive_grid);
        try mundane.put(room_label, mundane_grid);

        std.log.debug("{c}", .{room_label});
    }
}

const Vec2 = @Vector(2, usize);
const Vec2i = @Vector(2, isize);
const Link = struct {
    point: Vec2,
    distance: usize,
};

const RoomLinks = std.AutoHashMap(Vec2, std.ArrayList(Link));

fn bfs(grid: *Grid, start: Vec2, exits: *std.ArrayList(Link), allocator: std.mem.Allocator) !void {
    const last = grid.items.len - 1;
    var seen: std.AutoHashMap(Vec2, void) = .init(allocator);
    defer seen.deinit();
    var queue: std.ArrayList(Link) = .empty;
    defer queue.deinit(allocator);
    try seen.put(start, {});
    try queue.append(allocator, .{ .point = start, .distance = 0 });

    var head: usize = 0;
    while (head < queue.items.len) : (head += 1) {
        const current = queue.items[head];
        for ([_]Vec2i{ .{ 0, 1 }, .{ 1, 0 }, .{ 0, -1 }, .{ -1, 0 } }) |d| {
            const next = @as(Vec2i, @intCast(current.point)) + d;
            if (next[0] < 0 or next[0] > last or next[1] < 0 or next[1] > last) continue;
            const np: Vec2 = @intCast(next);
            if (grid.items[np[0]][np[1]] != '.' or seen.contains(np)) continue;
            try seen.put(np, {});
            const link: Link = .{ .point = np, .distance = current.distance + 1 };
            if (np[0] == 0 or np[0] == last or np[1] == 0 or np[1] == last) {
                try exits.append(allocator, link);
            }
            try queue.append(allocator, link);
        }
    }
}

fn find_links(grid: *Grid, links: *RoomLinks, allocator: std.mem.Allocator) !void {
    const last = grid.items.len - 1;

    for (0..last + 1) |i| {
        for ([_]Vec2{ .{ 0, i }, .{ i, 0 }, .{ last, i }, .{ i, last } }) |p| {
            if (grid.items[p[0]][p[1]] != '.') {
                continue;
            }

            var exits: std.ArrayList(Link) = .empty;
            try bfs(grid, p, &exits, allocator);
            try links.put(p, exits);
        }
    }
}

fn by_distance(_: void, a: Link, b: Link) std.math.Order {
    return std.math.order(a.distance, b.distance);
}

const Queue = std.PriorityQueue(Link, void, by_distance);

fn relax(queue: *Queue, best: *std.AutoHashMap(Vec2, usize), point: Vec2, distance: usize, allocator: std.mem.Allocator) !void {
    const entry = try best.getOrPut(point);
    if (entry.found_existing and entry.value_ptr.* <= distance) {
        return;
    }
    entry.value_ptr.* = distance;
    try queue.push(allocator, .{ .point = point, .distance = distance });
}

fn compose(grid: Grid, size: usize, children: std.AutoHashMap(u8, RoomLinks), allocator: std.mem.Allocator) !RoomLinks {
    const width = grid.items.len * size;
    const tile: Vec2 = @splat(size);
    var result = RoomLinks.init(allocator);
    var best = std.AutoHashMap(Vec2, usize).init(allocator);
    defer best.deinit();
    var queue: Queue = .empty;
    defer queue.deinit(allocator);

    for (grid.items, 0..) |row, i| {
        for (row, 0..) |name, j| {
            if (i != 0 and j != 0 and i + 1 != grid.items.len and j + 1 != row.len) {
                continue;
            }
            var doors = children.get(name).?.iterator();
            while (doors.next()) |door| {
                if (door.value_ptr.items.len == 0) {
                    continue;
                }
                const start = @as(Vec2, .{ i * size, j * size }) + door.key_ptr.*;
                if (!on_boundary(start, width)) {
                    continue;
                }
                var exits: std.ArrayList(Link) = .empty;
                best.clearRetainingCapacity();
                try relax(&queue, &best, start, 0, allocator);
                while (queue.pop()) |current| {
                    const p = current.point;
                    if (current.distance != best.get(p).?) continue;
                    if (!std.meta.eql(p, start) and on_boundary(p, width)) {
                        try exits.append(allocator, current);
                    }

                    const child = children.get(grid.items[p[0] / size][p[1] / size]).?;
                    const local = p % tile;
                    const links = child.get(local).?;
                    for (links.items) |link| {
                        // Convert local exit into global exit.
                        try relax(&queue, &best, p - local + link.point, current.distance + link.distance, allocator);
                    }

                    // Determine which neighbouring grid to enter.
                    var next = p;
                    if (local[1] == 0 and p[1] > 0) {
                        next[1] -= 1;
                    } else if (local[1] == size - 1 and p[1] + 1 < width) {
                        next[1] += 1;
                    } else if (local[0] == 0 and p[0] > 0) {
                        next[0] -= 1;
                    } else if (local[0] == size - 1 and p[0] + 1 < width) {
                        next[0] += 1;
                    } else {
                        continue;
                    }
                    const neighbor = children.get(grid.items[next[0] / size][next[1] / size]).?;
                    if (neighbor.contains(next % tile)) {
                        // Crossing between two child grids.
                        try relax(&queue, &best, next, current.distance + 1, allocator);
                    }
                }
                if (exits.items.len > 0) {
                    try result.put(start, exits);
                }
            }
        }
    }
    return result;
}

fn on_boundary(p: Vec2, width: usize) bool {
    return p[0] == 0 or p[1] == 0 or p[0] == width - 1 or p[1] == width - 1;
}

fn find(
    k: usize,
    expansions: usize,
    recursive: std.AutoHashMap(u8, Grid),
    mundane_links: std.AutoHashMap(u8, RoomLinks),
    allocator: std.mem.Allocator,
) !usize {
    var children = mundane_links;
    var size = k;
    for (0..expansions) |_| {
        var parents = std.AutoHashMap(u8, RoomLinks).init(allocator);
        var rooms = recursive.iterator();
        while (rooms.next()) |room| {
            try parents.put(room.key_ptr.*, try compose(room.value_ptr.*, size, children, allocator));
        }
        children = parents;
        size *= k;
    }
    const workshop = try compose(recursive.get('T').?, size, children, allocator);
    var doors = workshop.iterator();
    var shortest: ?usize = null;
    while (doors.next()) |door| {
        if (door.key_ptr[1] != 0) continue;
        for (door.value_ptr.items) |exit| {
            if (exit.point[1] == size * k - 1) shortest = @min(shortest orelse exit.distance, exit.distance);
        }
    }
    return shortest orelse 0;
}

test "example" {
    std.testing.log_level = .debug;
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();

    const allocator = arena.allocator();
    const file = @embedFile("example");

    var recursive: std.AutoHashMap(u8, Grid) = .init(allocator);
    var mundane: std.AutoHashMap(u8, Grid) = .init(allocator);
    var mundane_links: std.AutoHashMap(u8, RoomLinks) = .init(allocator);

    try parse(file, &recursive, &mundane, allocator);

    var m_itr = mundane.iterator();
    while (m_itr.next()) |entry| {
        const t = entry.key_ptr.*;
        std.log.debug("table {c}", .{t});
        var links: RoomLinks = .init(allocator);
        try find_links(entry.value_ptr, &links, allocator);

        try mundane_links.put(t, links);
    }

    const result = try find(5, 0, recursive, mundane_links, allocator);
    try std.testing.expectEqual(@as(usize, 40), result);
}
