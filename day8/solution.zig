const std = @import("std");

pub fn main(init: std.process.Init) !void {
    const allocator = init.arena.allocator();
    var args = init.minimal.args.iterate();

    _ = args.next().?;

    const filename = args.next().?;
    const file = try std.Io.Dir.cwd().readFileAlloc(init.io, filename, allocator, .unlimited);

    var lines = std.mem.tokenizeScalar(u8, file, '\n');
    const seed = lines.next().?[6..];
    const start = try std.fmt.parseInt(usize, lines.next().?[16..], 10);
    const length = try std.fmt.parseInt(usize, lines.next().?[17..], 10);

    const part1 = try trivial_password(seed, start, length, allocator);
    const part2 = try smart_password(seed, start + 100000000000000, length, allocator);

    var buffer: [128]u8 = undefined;

    try std.Io.File.stdout().writeStreamingAll(
        init.io,
        try std.fmt.bufPrint(&buffer, "part1: {s}\npart2: {s}\n", .{ part1, part2 }),
    );
}

fn trivial_password(seed: []const u8, start: usize, length: usize, allocator: std.mem.Allocator) ![]u8 {
    var string = try allocator.alloc(u8, start + length + 1);
    defer allocator.free(string);
    var head = seed.len;
    var tail: usize = 0;
    var itr: usize = 1;

    for (seed, 0..) |c, i| {
        string[i] = c;
    }

    while (head < start + length) {
        const max = if (head + itr > start + length) start + length - head else itr;
        std.log.debug("{d}", .{max});
        for (0..max) |i| {
            string[head + i] = string[tail + itr - i - 1];
            std.log.debug("{d} {d}", .{ head + i, tail + itr - i - 1 });
        }
        head += itr;
        tail += 1;
        itr += 1;
        std.log.debug("{s}", .{string});
    }

    const result = try allocator.dupe(u8, string[start - 1 .. start + length - 1]);
    return result;
}

// https://en.wikipedia.org/wiki/Triangular_number
fn smart_password(seed: []const u8, start: usize, length: usize, allocator: std.mem.Allocator) ![]u8 {
    // s = seed.len
    // n is the 1-indexed iteration
    //
    // head = s + n(n-1)/2                 -> (1)
    // tail = n - 1                       -> (2)
    //
    // applying Sridharacharya on (1):
    // n = 0.5 + sqrt(0.25 + 2 * (head - s))
    //
    // generalizing for any 0-indexed position p:
    // n(p) = floor(0.5 + sqrt(0.25 + 2 * (p - s)))
    //
    // string[head + i] = string[tail + n - i - 1]
    // string[p] = string[p']
    //
    // p = head + i
    // i = p - head
    // i = p - s - n(n-1)/2
    //
    // p' = tail + n - i - 1
    //    = n - 1 + n - i - 1
    //    = 2n - 2 - i
    //    = 2(n-1) - p + s + n(n-1)/2
    //
    // repeatedly substitute p with p' while p >= s
    const result = try allocator.alloc(u8, length);

    for (result, 0..) |*c, i| {
        c.* = char_at(seed, start - 1 + i);
    }

    return result;
}

fn char_at(seed: []const u8, index: usize) u8 {
    var p: u128 = index;
    const s: u128 = seed.len;

    while (p >= s) {
        const k = (1 + isqrt(1 + 8 * (p - s))) / 2;
        const head = s + k * (k - 1) / 2;

        p = 2 * k - 2 - (p - head);
    }

    return seed[@intCast(p)];
}

fn isqrt(n: u128) u128 {
    if (n < 2) return n;

    var x = n;
    var y = (x + 1) / 2;

    while (y < x) {
        x = y;
        y = (x + n / x) / 2;
    }

    return x;
}

test "given example" {
    std.testing.log_level = .debug;
    const seed = "abcde";
    const start: usize = 60;
    const length: usize = 8;

    const pass = try trivial_password(seed, start, length, std.testing.allocator);
    try std.testing.expectEqualStrings(
        "dceacbed",
        pass,
    );
    const pass2 = try smart_password(seed, 100000000000000 + start, length, std.testing.allocator);

    try std.testing.expectEqualStrings(
        "edebcaac",
        pass2,
    );
    std.testing.allocator.free(pass);
    std.testing.allocator.free(pass2);
}
