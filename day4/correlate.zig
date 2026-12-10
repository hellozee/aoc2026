const std = @import("std");

const ValueType = usize;

fn autocorrelate(array: []const ValueType, allocator: std.mem.Allocator) ![]ValueType {
    const related = try allocator.alloc(ValueType, array.len);
    errdefer allocator.free(related);

    @memset(related, 0);

    for (0..array.len) |i| {
        var total: ValueType = 0;
        for (i..array.len) |j| {
            total += array[j - i] * array[j];
        }
        related[i] = total;
    }

    return related;
}

fn pattern_size(string: []const u8, allocator: std.mem.Allocator) !usize {
    const mask = try allocator.alloc(ValueType, string.len);
    defer allocator.free(mask);

    for (string, mask) |c, *m| {
        m.* = @intFromBool(c != '?');
    }

    const conflicts = try autocorrelate(mask, allocator);
    defer allocator.free(conflicts);

    for ("roygvb") |colour| {
        for (string, mask) |c, *m| {
            m.* = @intFromBool(c == colour);
        }

        const related = try autocorrelate(mask, allocator);
        defer allocator.free(related);

        for (conflicts, related) |*a, b| {
            a.* -= b;
        }
    }

    for (1..string.len) |period| {
        var lag = period;

        while (lag < string.len) : (lag += period) {
            if (conflicts[lag] != 0) {
                break;
            }
        } else {
            return period;
        }
    }

    return string.len;
}

fn remove_new_lines(buf: []u8) []u8 {
    var i: usize = 0;

    for (buf) |c| {
        if (c != '\n' and c != '\r') {
            buf[i] = c;
            i += 1;
        }
    }

    return buf[0..i];
}

pub fn main(init: std.process.Init) !void {
    const allocator = init.arena.allocator();

    var args = init.minimal.args.iterate();

    _ = args.next().?;

    const filename = args.next() orelse return error.MissingFile;

    const file = try std.Io.Dir.cwd().readFileAlloc(
        init.io,
        filename,
        allocator,
        .unlimited,
    );

    var lines = std.mem.tokenizeAny(u8, file, "\r\n");

    var part1: usize = 0;

    while (lines.next()) |line| {
        part1 += try pattern_size(line, allocator);
    }

    const part2 = try pattern_size(remove_new_lines(file), allocator);

    var output: [128]u8 = undefined;

    try std.Io.File.stdout().writeStreamingAll(
        init.io,
        try std.fmt.bufPrint(&output, "part1: {d}\npart2: {d}", .{ part1, part2 }),
    );
}

test "testing things" {
    std.testing.log_level = .debug;
    const expect = std.testing.expect;
    const allocator = std.testing.allocator;
    try expect(try pattern_size("rgbrgbrgb", allocator) == 3);
    try expect(try pattern_size("?rv", allocator) == 2);
    try expect(try pattern_size("o??v???y", allocator) == 5);
    try expect(try pattern_size("??bg?v??", allocator) == 4);
    try expect(try pattern_size("??b?????", allocator) == 1);
    try expect(try pattern_size("???", allocator) == 1);
}
