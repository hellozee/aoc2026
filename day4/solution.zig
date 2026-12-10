const std = @import("std");

fn check_if_same(string: []const u8, pattern_len: usize) bool {
    for (0..pattern_len) |start| {
        var known: u8 = '?';
        var i = start;

        while (i < string.len) : (i += pattern_len) {
            const c = string[i];
            if (c == '?') {
                continue;
            }
            if (known == '?') {
                known = c;
            } else if (known != c) {
                return false;
            }
        }
    }

    return true;
}

fn pattern_size(string: []const u8) usize {
    if (string.len == 0) {
        return 0;
    }

    var seen: std.StaticBitSet(256) = .empty;

    for (string) |c| {
        if (c != '?') {
            seen.set(c);
        }
    }

    const minimum = @max(seen.count(), 1);

    for (minimum..string.len) |i| {
        std.log.debug("{s}", .{string[0..i]});
        const res = check_if_same(string, i);
        std.log.debug("{any}", .{res});
        if (res) {
            return i;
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
        part1 += pattern_size(line);
    }

    const part2 = pattern_size(remove_new_lines(file));

    var output: [128]u8 = undefined;

    try std.Io.File.stdout().writeStreamingAll(
        init.io,
        try std.fmt.bufPrint(&output, "part1: {d}\npart2: {d}", .{ part1, part2 }),
    );
}

test "testing things" {
    // std.testing.log_level = .debug;
    const expect = std.testing.expect;
    try expect(pattern_size("rgbrgbrgb") == 3);
    try expect(pattern_size("?rv") == 2);
    try expect(pattern_size("o??v???y") == 5);
    try expect(pattern_size("??bg?v??") == 4);
    try expect(pattern_size("??b?????") == 1);
    try expect(pattern_size("???") == 1);
}
