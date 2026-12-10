const std = @import("std");

const pipes = [_]u8{ 'J', '|', '7', 'L', '-', 'F' };
const masks = [_]usize{ 3, 5, 6, 9, 10, 12 };

const UP: usize = 1;
const LEFT: usize = 2;
const DOWN: usize = 4;
const RIGHT: usize = 8;

pub fn main(init: std.process.Init) !void {
    const allocator = init.arena.allocator();
    var args = init.minimal.args.iterate();

    _ = args.next().?;
    const filename = args.next().?;

    const file = try std.Io.Dir.cwd().readFileAlloc(
        init.io,
        filename,
        allocator,
        .unlimited,
    );

    var lines = std.mem.tokenizeScalar(u8, file, '\n');

    var grid: std.ArrayList([]u8) = .empty;

    while (lines.next()) |line| {
        try grid.append(allocator, @constCast(line));
    }

    while (fill_grid(grid.items)) {}

    const part1 = calculate_cost(grid.items);

    if (!try solve_part2(allocator, grid.items)) {
        return error.NoSolution;
    }

    const part2 = calculate_cost(grid.items);

    var buffer: [128]u8 = undefined;

    try std.Io.File.stdout().writeStreamingAll(
        init.io,
        try std.fmt.bufPrint(&buffer, "part1: {d}\npart2: {d}\n", .{ part1, part2 }),
    );
}

fn calculate_cost(grid: [][]u8) usize {
    var total: usize = 0;

    for (grid, 0..) |row, i| {
        std.log.debug("{s}", .{row});

        for (row, 0..) |char, j| {
            const cost: usize = switch (char) {
                '|' => 2,
                '-' => 3,
                'F' => 5,
                '7' => 7,
                'L' => 11,
                'J' => 13,
                else => continue,
            };

            total += (1 + i + j * 1000) * cost;
        }
    }

    return total;
}

fn pipe_mask(tile: u8) usize {
    for (pipes, masks) |pipe, mask| {
        if (pipe == tile) {
            return mask;
        }
    }

    return 0;
}

fn fill_grid(grid: [][]u8) bool {
    var progress: bool = false;

    for (grid, 0..) |row, i| {
        for (row, 0..) |char, j| {
            if (char != '.') continue;

            var p: [6]u8 = undefined;
            const count = possibilities(grid, i, j, &p);

            if (count == 1) {
                grid[i][j] = p[0];
                progress = true;
            }
        }
    }

    return progress;
}

fn figure_candidate(grid: [][]u8, i: usize, j: usize) usize {
    var missing: usize = 0;

    if (i > 0 and
        (grid[i - 1][j] == '|' or
            grid[i - 1][j] == 'F' or
            grid[i - 1][j] == '7'))
    {
        missing |= 1;
    }

    if (j > 0 and
        (grid[i][j - 1] == '-' or
            grid[i][j - 1] == 'F' or
            grid[i][j - 1] == 'L'))
    {
        missing |= 2;
    }

    if (i < grid.len - 1 and
        (grid[i + 1][j] == '|' or
            grid[i + 1][j] == 'L' or
            grid[i + 1][j] == 'J'))
    {
        missing |= 4;
    }

    if (j < grid[i].len - 1 and
        (grid[i][j + 1] == '-' or
            grid[i][j + 1] == 'J' or
            grid[i][j + 1] == '7'))
    {
        missing |= 8;
    }

    if (i == 0 or
        grid[i - 1][j] == '-' or
        grid[i - 1][j] == 'L' or
        grid[i - 1][j] == 'J' or
        grid[i - 1][j] == '#')
    {
        missing |= 16;
    }

    if (j == 0 or
        grid[i][j - 1] == '|' or
        grid[i][j - 1] == 'J' or
        grid[i][j - 1] == '7' or
        grid[i][j - 1] == '#')
    {
        missing |= 32;
    }

    if (i == grid.len - 1 or
        grid[i + 1][j] == '-' or
        grid[i + 1][j] == 'F' or
        grid[i + 1][j] == '7' or
        grid[i + 1][j] == '#')
    {
        missing |= 64;
    }

    if (j == grid[i].len - 1 or
        grid[i][j + 1] == '|' or
        grid[i][j + 1] == 'F' or
        grid[i][j + 1] == 'L' or
        grid[i][j + 1] == '#')
    {
        missing |= 128;
    }

    return missing;
}

fn possibilities(
    grid: [][]u8,
    i: usize,
    j: usize,
    result: *[6]u8,
) usize {
    const c = figure_candidate(grid, i, j);

    const missing = c & 0xF;
    const closed = c >> 4;

    var count: usize = 0;

    for (pipes, masks) |pipe, mask| {
        if ((mask & missing) != missing) {
            continue;
        }
        if ((mask & closed) != 0) {
            continue;
        }

        result[count] = pipe;
        count += 1;
    }

    return count;
}

const Solver = struct {
    grid: [][]u8,
    width: usize,
    total: usize,
    parents: []usize,
    sizes: []usize,
    trail: []Placement,
    placed: usize = 0,

    const Placement = struct {
        cell: usize,
        merged: [2]usize = undefined,
        merges: usize = 0,
    };

    fn root(self: Solver, cell: usize) usize {
        var id = cell;
        while (self.parents[id] != id) {
            id = self.parents[id];
        }
        return id;
    }

    fn neighbours(self: Solver, cell: usize, tile: u8) [2]usize {
        const mask = pipe_mask(tile);
        var ends: [2]usize = undefined;
        var count: usize = 0;
        for ([_]usize{ UP, LEFT, DOWN, RIGHT }) |dir| {
            if (mask & dir == 0) continue;
            ends[count] = switch (dir) {
                UP => cell - self.width,
                LEFT => cell - 1,
                DOWN => cell + self.width,
                RIGHT => cell + 1,
                else => unreachable,
            };
            count += 1;
        }
        return ends;
    }

    fn place(self: *Solver, cell: usize, tile: u8) void {
        const entry = &self.trail[self.placed];
        entry.* = .{ .cell = cell };
        self.placed += 1;
        self.grid[cell / self.width][cell % self.width] = tile;
        self.sizes[cell] = 1;
        for (self.neighbours(cell, tile)) |end| {
            if (self.sizes[end] == 0) {
                continue;
            }
            var a = self.root(cell);
            var b = self.root(end);
            if (a == b) {
                continue;
            }
            if (self.sizes[a] < self.sizes[b]) {
                std.mem.swap(usize, &a, &b);
            }
            self.parents[b] = a;
            self.sizes[a] += self.sizes[b];
            entry.merged[entry.merges] = b;
            entry.merges += 1;
        }
    }

    fn undo(self: *Solver, checkpoint: usize) void {
        while (self.placed > checkpoint) {
            self.placed -= 1;
            const entry = self.trail[self.placed];
            var n = entry.merges;
            while (n > 0) {
                n -= 1;
                const b = entry.merged[n];
                self.sizes[self.parents[b]] -= self.sizes[b];
                self.parents[b] = b;
            }
            self.sizes[entry.cell] = 0;
            self.grid[entry.cell / self.width][entry.cell % self.width] = '.';
        }
    }

    fn candidates(self: Solver, cell: usize, result: *[6]u8) usize {
        const n = possibilities(self.grid, cell / self.width, cell % self.width, result);
        var count: usize = 0;
        for (result[0..n]) |tile| {
            const ends = self.neighbours(cell, tile);
            const component = self.root(ends[0]);
            if (component == self.root(ends[1]) and self.sizes[component] + 1 != self.total) {
                continue;
            }
            result[count] = tile;
            count += 1;
        }
        return count;
    }

    fn search(self: *Solver) bool {
        while (self.placed < self.total) {
            const before = self.placed;
            var best: [6]u8 = undefined;
            var best_count: usize = 7;
            var best_cell: usize = undefined;
            for (self.grid, 0..) |row, i| {
                for (row, 0..) |tile, j| {
                    if (tile != '.') {
                        continue;
                    }
                    const cell = i * self.width + j;
                    var options: [6]u8 = undefined;
                    const count = self.candidates(cell, &options);
                    if (count == 0) {
                        return false;
                    }
                    if (count == 1) {
                        self.place(cell, options[0]);
                    } else if (count < best_count) {
                        best = options;
                        best_count = count;
                        best_cell = cell;
                    }
                }
            }
            if (self.placed != before) continue;
            for (best[0..best_count]) |tile| {
                self.place(best_cell, tile);
                if (self.search()) return true;
                self.undo(before);
            }
            return false;
        }
        return true;
    }
};

fn solve_part2(allocator: std.mem.Allocator, grid: [][]u8) !bool {
    if (grid.len == 0) {
        return false;
    }

    const width = grid[0].len;
    const cells = grid.len * width;
    const parents = try allocator.alloc(usize, cells);
    defer allocator.free(parents);
    const sizes = try allocator.alloc(usize, cells);
    defer allocator.free(sizes);
    const trail = try allocator.alloc(Solver.Placement, cells);
    defer allocator.free(trail);
    for (parents, 0..) |*parent, id| {
        parent.* = id;
    }

    @memset(sizes, 0);
    var solver = Solver{ .grid = grid, .width = width, .total = 0, .parents = parents, .sizes = sizes, .trail = trail };
    for (grid) |row| {
        for (row) |tile| {
            if (tile != '#') {
                solver.total += 1;
            }
        }
    }
    for (grid, 0..) |row, i| {
        for (row, 0..) |tile, j| {
            if (tile == '.' or tile == '#') {
                continue;
            }
            const cell = i * width + j;
            var options: [6]u8 = undefined;
            const count = solver.candidates(cell, &options);
            if (std.mem.indexOfScalar(u8, options[0..count], tile) == null) {
                return false;
            }
            solver.place(cell, tile);
        }
    }
    const checkpoint = solver.placed;
    if (solver.total != 0 and solver.search()) {
        return true;
    }
    solver.undo(checkpoint);
    return false;
}

test "from example" {
    std.testing.log_level = .debug;

    var grid = [_][10]u8{
        "..........".*,
        ".|.F..|...".*,
        "..|....-..".*,
        "...L.F-..J".*,
        "L...#...-.".*,
        ".....-...|".*,
        "..7#L..|..".*,
        "|.........".*,
        "..||..-.-.".*,
        "..........".*,
    };

    var rows: [grid.len][]u8 = undefined;

    for (&grid, &rows) |*row, *slice| {
        slice.* = row[0..];
    }

    while (fill_grid(&rows)) {}

    const part1 = calculate_cost(&rows);

    std.log.debug("part1: {d}", .{part1});

    try std.testing.expect(try solve_part2(std.testing.allocator, &rows));

    const part2 = calculate_cost(&rows);

    std.log.debug("part2: {d}", .{part2});
}
