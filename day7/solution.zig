const std = @import("std");

pub fn main(init: std.process.Init) !void {
    const allocator = init.arena.allocator();

    var args = init.minimal.args.iterate();
    _ = args.next().?;

    const filename = args.next() orelse {
        return error.MissingFileName;
    };

    const file = try std.Io.Dir.cwd().readFileAlloc(init.io, filename, allocator, .unlimited);

    var lines = std.mem.tokenizeScalar(u8, file, '\n');

    var equations: std.ArrayList(Equation) = .empty;

    var symbols: std.StringHashMap(usize) = .init(allocator);

    var i: usize = 0;

    while (lines.next()) |line| {
        var vars: std.ArrayList([]const u8) = .empty;
        var coeffs: std.ArrayList(Point) = .empty;
        var tokens = std.mem.tokenizeScalar(u8, line, ' ');
        const rhs = try parse(&tokens, &vars, &coeffs, allocator);
        const equation: Equation = .{ .rhs = rhs, .vars = vars, .coeffs = coeffs };
        try equations.append(allocator, equation);

        for (vars.items) |v| {
            if (symbols.contains(v)) {
                continue;
            }
            try symbols.put(v, i);
            i += 1;
        }
    }

    var matrix: std.ArrayList([]Point) = .empty;
    var rightside = try allocator.alloc(Point, equations.items.len);

    for (equations.items, 0..) |eq, j| {
        rightside[j] = eq.rhs;

        var row = try allocator.alloc(Point, symbols.count());
        @memset(row, Point{});

        for (eq.vars.items, eq.coeffs.items) |v, c| {
            const idx = symbols.get(v).?;
            row[idx].x += c.x;
            row[idx].y += c.y;
        }

        try matrix.append(allocator, row);
    }
    std.log.debug("{d}", .{symbols.count()});

    var buffer: [1024]u8 = undefined;
    const part1 = try solve(matrix.items, rightside, symbols.get("SHOVEL").?);
    const part2 = try solve(matrix.items, rightside, symbols.get("X").?);

    try std.Io.File.stdout().writeStreamingAll(
        init.io,
        try std.fmt.bufPrint(&buffer, "part1: {any}\npart2: {any}\n", .{ part1, part2 }),
    );
}

fn solve(matrix: [][]Point, rhs: []Point, target: usize) !Point {
    const row_count = matrix.len;
    const column_count = matrix[0].len;
    const eps = 1e-10;

    var r: usize = 0;

    for (0..column_count) |c| {
        if (r == row_count) {
            break;
        }
        if (c == target) {
            continue;
        }

        var pivot = r;

        for (r..row_count) |i| {
            if (@abs(matrix[i][c].x) > @abs(matrix[pivot][c].x)) {
                pivot = i;
            }
        }

        if (@abs(matrix[pivot][c].x) < eps) {
            continue;
        }

        std.mem.swap([]Point, &matrix[r], &matrix[pivot]);
        std.mem.swap(Point, &rhs[r], &rhs[pivot]);

        for (r + 1..row_count) |i| {
            const factor = matrix[i][c].x / matrix[r][c].x;
            if (factor == 0) {
                continue;
            }

            for (0..column_count) |j| {
                matrix[i][j].x -= factor * matrix[r][j].x;
                matrix[i][j].y -= factor * matrix[r][j].y;
            }

            rhs[i].x -= factor * rhs[r].x;
            rhs[i].y -= factor * rhs[r].y;
        }

        r += 1;
    }

    for (matrix[r..], rhs[r..]) |row, value| {
        if (@abs(row[target].x) >= eps) {
            return .{
                .x = value.x / row[target].x,
                .y = value.y / row[target].y,
            };
        }
    }
    return error.NoUniqueSolution;
}

const Point = struct {
    x: f64 = 0,
    y: f64 = 0,
};

const Equation = struct {
    rhs: Point,
    vars: std.ArrayList([]const u8),
    coeffs: std.ArrayList(Point),
};

fn parse(
    tokens: *std.mem.TokenIterator(u8, .scalar),
    vars: *std.ArrayList([]const u8),
    coeffs: *std.ArrayList(Point),
    allocator: std.mem.Allocator,
) !Point {
    const v1 = tokens.next().?;
    _ = tokens.next().?; // is
    const itype = tokens.next().?;
    var rhs: Point = .{};
    const otherside: Point = .{
        .x = @as(f64, -1),
        .y = @as(f64, -1),
    };

    if (std.mem.findScalar(u8, itype, ',') != null) {
        var values = std.mem.tokenizeScalar(u8, itype, ',');
        const x = try std.fmt.parseFloat(f64, values.next().?);
        const y = try std.fmt.parseFloat(f64, values.next().?);
        _ = tokens.next().?; // from
        const dest = tokens.next().?;

        try vars.append(allocator, v1);
        try coeffs.append(allocator, .{ .x = @as(f64, 1), .y = @as(f64, 1) });

        try vars.append(allocator, dest);
        try coeffs.append(allocator, otherside);
        rhs = .{ .x = x, .y = y };
    } else if (itype.len == 2) {
        var values = std.mem.tokenizeScalar(u8, tokens.next().?, ',');
        const value_x = values.next().?;
        const value_y = values.next().?;
        const x = try std.fmt.parseFloat(f64, value_x);
        const y = try std.fmt.parseFloat(f64, value_y);

        try vars.append(allocator, v1);
        try coeffs.append(allocator, .{ .x = @as(f64, 1), .y = @as(f64, 1) });

        rhs = .{ .x = x, .y = y };
    } else if (itype.len == 7) {
        const way1 = tokens.next().?; // A
        _ = tokens.next().?; // and
        const way2 = tokens.next().?; // B

        try vars.append(allocator, v1);
        try coeffs.append(allocator, .{ .x = @as(f64, 2), .y = @as(f64, 2) });

        try vars.append(allocator, way1);
        try coeffs.append(allocator, otherside);
        try vars.append(allocator, way2);
        try coeffs.append(allocator, otherside);
    }

    return rhs;
}
