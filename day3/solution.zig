const std = @import("std");

fn has_hash(grid: [][]const u8, x: isize, y: isize) bool {
    if (x < 0 or y < 0) return false;

    const col: usize = @intCast(x);
    const row: usize = @intCast(y);

    if (row >= grid.len) return false;
    if (col >= grid[row].len) return false;

    return grid[row][col] == '#';
}

fn count_squares(x: usize, y: usize, grid: [][]const u8) usize {
    const height = grid.len;
    const width = grid[0].len;

    const ax: isize = @intCast(x);
    const ay: isize = @intCast(y);

    var count: usize = 0;

    for (y..height) |i| {
        for (x + 1..width) |j| {
            if (grid[i][j] != '#') continue;

            const bx: isize = @intCast(j);
            const by: isize = @intCast(i);

            const dx = bx - ax;
            const dy = by - ay;

            const cx = ax - dy;
            const cy = ay + dx;

            const dx4 = bx - dy;
            const dy4 = by + dx;

            if (has_hash(grid, cx, cy) and
                has_hash(grid, dx4, dy4))
            {
                count += 1;
            }
        }
    }

    return count;
}

pub fn main(init: std.process.Init) !void {
    const allocator = init.arena.allocator();
    var args = init.minimal.args.iterate();

    _ = args.next();
    const input = args.next() orelse {
        return error.MissingInputFile;
    };

    const file = try std.Io.Dir.cwd().readFileAlloc(init.io, input, allocator, .unlimited);

    var rows: std.ArrayList([]const u8) = .empty;

    var lines = std.mem.tokenizeAny(u8, file, "\r\n");

    while (lines.next()) |line| {
        try rows.append(allocator, line);
    }

    const grid = rows.items;

    const height = grid.len;
    const width = grid[0].len;

    var part1: usize = 0;

    for (0..height) |i| {
        for (0..width) |j| {
            if (grid[i][j] != '#') {
                continue;
            }
            for (j + 1..width) |k| {
                if (grid[i][k] != '#') {
                    continue;
                }
                const delta = k - j;
                const new_i = i + delta;
                const new_j = j + delta;
                if (new_i < height and grid[new_i][j] == '#' and grid[new_i][new_j] == '#') {
                    part1 += 1;
                }
            }
        }
    }

    var part2: usize = 0;
    for (0..height) |i| {
        for (0..width) |j| {
            if (grid[i][j] != '#') {
                continue;
            }

            part2 += count_squares(j, i, grid);
        }
    }

    std.log.debug("part1: {d}", .{part1});
    std.log.debug("part2: {d}", .{part2});
}
