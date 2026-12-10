const std = @import("std");

const f64i = std.math.Complex(f64);
const ValueType = f64i;

fn fft_recursive(slice: []f64i, inverse: bool) void {
    if (slice.len <= 1) {
        return;
    }

    const half = slice.len / 2;
    const even = slice[0..half];
    const odd = slice[half..];

    fft_recursive(odd, inverse);
    fft_recursive(even, inverse);

    const float_len: f64 = @floatFromInt(slice.len);
    const factor: f64 = if (inverse) 2.0 else -2.0;

    for (0..half) |i| {
        const float_i: f64 = @floatFromInt(i);

        const theta: f64 = factor * std.math.pi * float_i / float_len;

        const weight: f64i = .init(std.math.cos(theta), std.math.sin(theta));

        const e = even[i];
        const temp = weight.mul(odd[i]);

        even[i] = e.add(temp);
        odd[i] = e.sub(temp);
    }
}

fn reverse_bits(index: usize, bits: usize) usize {
    var result: usize = 0;
    var value = index;

    for (0..bits) |_| {
        result <<= 1;
        result |= value & 1;
        value >>= 1;
    }

    return result;
}

fn bit_reverse_slice(data: []f64i) void {
    const bits = std.math.log2_int(usize, data.len);

    for (0..data.len) |i| {
        const j = reverse_bits(i, bits);
        if (i < j) {
            std.mem.swap(f64i, &data[i], &data[j]);
        }
    }
}

fn fft(slice: []ValueType, inverse: bool) void {
    if (slice.len <= 1) {
        return;
    }

    bit_reverse_slice(slice);
    fft_recursive(slice, inverse);

    if (inverse) {
        const n: f64 = @floatFromInt(slice.len);

        for (slice) |*v| {
            v.re /= n;
            v.im /= n;
        }
    }
}

fn power_spectrum(array: []ValueType) void {
    bit_reverse_slice(array);
    fft_recursive(array, false);
    for (array) |*a| {
        a.* = .init(a.re * a.re + a.im * a.im, 0);
    }
}

fn pattern_size(string: []const u8, allocator: std.mem.Allocator) !usize {
    if (string.len <= 1) return string.len;

    var n: usize = 1;
    while (n < 2 * string.len - 1) {
        n *= 2;
    }

    const mask = try allocator.alloc(ValueType, n);
    defer allocator.free(mask);

    const knowns = try allocator.alloc(ValueType, n);
    defer allocator.free(knowns);
    @memset(knowns, .init(0, 0));

    for (string, knowns[0..string.len]) |c, *m| {
        m.* = .init(@floatFromInt(@intFromBool(c != '?')), 0);
    }

    power_spectrum(knowns);

    for ("roygvb") |colour| {
        @memset(mask, .init(0, 0));
        for (string, mask[0..string.len]) |c, *m| {
            m.* = .init(@floatFromInt(@intFromBool(c == colour)), 0);
        }

        power_spectrum(mask);

        for (knowns, mask) |*a, b| {
            a.* = a.sub(b);
        }
    }

    fft(knowns, true);

    for (knowns) |val| {
        std.log.debug("{any}", .{val});
    }

    for (1..string.len) |period| {
        var lag = period;

        while (lag < string.len) : (lag += period) {
            if (@round(knowns[lag].re) != 0.0) {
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
