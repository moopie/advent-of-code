const std = @import("std");

pub fn minInstructions(
    allocator: std.mem.Allocator,
    barcode: []const u8,
) std.mem.Allocator.Error!usize {
    if (barcode.len <= 1) return 1;

    var known: std.ArrayList(usize) = .empty;
    defer known.deinit(allocator);
    for (barcode, 0..) |c, i| {
        if (c != '?') try known.append(allocator, i);
    }

    // forbidden[d] is true when two different colors are d apart.
    const forbidden = try allocator.alloc(bool, barcode.len);
    defer allocator.free(forbidden);
    @memset(forbidden, false);

    for (known.items, 0..) |i, a| {
        for (known.items[a + 1 ..]) |j| {
            if (barcode[i] != barcode[j]) forbidden[j - i] = true;
        }
    }

    var p: usize = 1;
    while (p < barcode.len) : (p += 1) {
        if (!dividesAnyForbidden(forbidden, p)) return p;
    }
    return barcode.len;
}

fn dividesAnyForbidden(forbidden: []const bool, p: usize) bool {
    var d = p;
    while (d < forbidden.len) : (d += p) {
        if (forbidden[d]) return true;
    }
    return false;
}

pub fn part1(
    allocator: std.mem.Allocator,
    lines: []const []const u8,
) std.mem.Allocator.Error!usize {
    var total: usize = 0;
    for (lines) |line| {
        const trimmed = std.mem.trimEnd(u8, line, "\r");
        if (trimmed.len == 0) continue;
        total += try minInstructions(allocator, trimmed);
    }
    return total;
}

pub fn part2(
    allocator: std.mem.Allocator,
    lines: []const []const u8,
) std.mem.Allocator.Error!usize {
    var barcode: std.ArrayList(u8) = .empty;
    defer barcode.deinit(allocator);
    for (lines) |line| {
        try barcode.appendSlice(allocator, std.mem.trimEnd(u8, line, "\r"));
    }
    return minInstructions(allocator, barcode.items);
}

test "aoc 2026 day 4 part 1" {
    const gpa = std.testing.allocator;

    try std.testing.expectEqual(3, try minInstructions(gpa, "rgbrgbrgbr"));
    try std.testing.expectEqual(2, try minInstructions(gpa, "?rv"));
    try std.testing.expectEqual(5, try minInstructions(gpa, "o??v???y"));
    try std.testing.expectEqual(4, try minInstructions(gpa, "??bg?v??"));
    try std.testing.expectEqual(1, try minInstructions(gpa, "??b?????"));
    try std.testing.expectEqual(1, try minInstructions(gpa, "???"));
    // Same pieces when split on '?', different gaps, different answers.
    try std.testing.expectEqual(3, try minInstructions(gpa, "r?v"));
    try std.testing.expectEqual(2, try minInstructions(gpa, "r??v"));

    const lines = [_][]const u8{
        "rgbrgbrgbr",
        "?rv",
        "o??v???y",
        "??bg?v??",
        "??b?????",
        "???",
    };
    try std.testing.expectEqual(16, try part1(gpa, &lines));
}

test "aoc 2026 day 4 part 2" {
    const gpa = std.testing.allocator;

    const part2_lines = [_][]const u8{
        "rro??",   "?g",     "?g???", "??r?????", "??g?",
        "??",      "yy?v?o", "???v",  "b?g??",    "?y??v?or",
        "????r?o", "??",     "?????", "?r??v?r",
    };
    try std.testing.expectEqual(
        16,
        try part2(gpa, &part2_lines),
    );
}
