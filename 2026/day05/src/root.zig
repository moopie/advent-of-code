const std = @import("std");

pub const Button = union(enum) {
    append: u64,
    mul: u64,
    div: u64,
    replace: struct { from: []const u8, to: []const u8 },
    oct,
    bksp,

    pub const ParseError = error{InvalidButton} || std.fmt.ParseIntError;

    pub fn parse(token: []const u8) ParseError!Button {
        if (token.len < 3 or token[0] != '[' or token[token.len - 1] != ']') {
            return error.InvalidButton;
        }
        const body = token[1 .. token.len - 1];

        if (std.mem.eql(u8, body, "oct")) return .oct;
        if (std.mem.eql(u8, body, "bksp")) return .bksp;
        if (body[0] == '*') return .{ .mul = try parseNum(body[1..]) };
        if (body[0] == '/') return .{ .div = try parseNum(body[1..]) };
        if (std.mem.indexOf(u8, body, "->")) |arrow| {
            const from = body[0..arrow];
            const to = body[arrow + 2 ..];
            if (from.len == 0) return error.InvalidButton;
            return .{ .replace = .{ .from = from, .to = to } };
        }
        return .{ .append = try parseNum(body) };
    }

    /// Returns the new display value, or null when the press cannot be
    /// represented (overflow, division by zero).
    pub fn press(self: Button, value: u64) ?u64 {
        var buf: [64]u8 = undefined;
        return switch (self) {
            .append => |a| if (value == 0) a else concat(value, a),
            .mul => |a| std.math.mul(u64, value, a) catch null,
            .div => |a| if (a == 0) null else value / a,
            .oct => parseDecimal(
                std.fmt.bufPrint(&buf, "{o}", .{value}) catch unreachable,
            ),
            .bksp => value / 10,
            .replace => |r| {
                const digits = std.fmt.bufPrint(&buf, "{d}", .{value}) catch
                    unreachable;
                var out: [256]u8 = undefined;
                const size = std.mem.replacementSize(u8, digits, r.from, r.to);
                if (size > out.len) return null;
                _ = std.mem.replace(u8, digits, r.from, r.to, &out);
                return parseDecimal(out[0..size]);
            },
        };
    }

    fn parseNum(s: []const u8) ParseError!u64 {
        return std.fmt.parseInt(u64, s, 10);
    }

    fn parseDecimal(s: []const u8) ?u64 {
        if (s.len == 0) return 0;
        return std.fmt.parseInt(u64, s, 10) catch null;
    }

    fn concat(value: u64, a: u64) ?u64 {
        var shift: u64 = 10;
        while (shift <= a) shift *= 10;
        const scaled = std.math.mul(u64, value, shift) catch return null;
        return std.math.add(u64, scaled, a) catch null;
    }
};

pub fn parseButtons(
    allocator: std.mem.Allocator,
    line: []const u8,
) (std.mem.Allocator.Error || Button.ParseError)![]Button {
    var buttons: std.ArrayList(Button) = .empty;
    errdefer buttons.deinit(allocator);

    var it = std.mem.tokenizeAny(u8, line, " \t\r");
    while (it.next()) |token| {
        try buttons.append(allocator, try Button.parse(token));
    }
    return buttons.toOwnedSlice(allocator);
}

pub const Limits = struct {
    /// Stop after this many presses; null means keep going until no new
    /// values appear.
    max_presses: ?usize = null,
    /// Presses that would produce a value above this do nothing.
    max_value: u64 = std.math.maxInt(u64),
};

/// Sum of every distinct value reachable from 0 within `limits`.
pub fn sumReachable(
    allocator: std.mem.Allocator,
    buttons: []const Button,
    limits: Limits,
) std.mem.Allocator.Error!u64 {
    var seen: std.AutoHashMapUnmanaged(u64, void) = .empty;
    defer seen.deinit(allocator);
    var frontier: std.ArrayList(u64) = .empty;
    defer frontier.deinit(allocator);
    var next: std.ArrayList(u64) = .empty;
    defer next.deinit(allocator);

    try seen.put(allocator, 0, {});
    try frontier.append(allocator, 0);

    var presses: usize = 0;
    while (frontier.items.len > 0) : (presses += 1) {
        if (limits.max_presses) |max| if (presses == max) break;
        next.clearRetainingCapacity();
        for (frontier.items) |value| {
            for (buttons) |button| {
                const result = button.press(value) orelse continue;
                if (result > limits.max_value) continue;
                const entry = try seen.getOrPut(allocator, result);
                if (!entry.found_existing) try next.append(allocator, result);
            }
        }
        std.mem.swap(std.ArrayList(u64), &frontier, &next);
    }

    var total: u64 = 0;
    var keys = seen.keyIterator();
    while (keys.next()) |k| total += k.*;
    return total;
}

fn solve(
    allocator: std.mem.Allocator,
    lines: []const []const u8,
    limits: Limits,
) (std.mem.Allocator.Error || Button.ParseError)!u64 {
    var total: u64 = 0;
    for (lines) |line| {
        if (std.mem.trim(u8, line, " \t\r").len == 0) continue;
        const buttons = try parseButtons(allocator, line);
        defer allocator.free(buttons);
        total += try sumReachable(allocator, buttons, limits);
    }
    return total;
}

pub fn part1(
    allocator: std.mem.Allocator,
    lines: []const []const u8,
) (std.mem.Allocator.Error || Button.ParseError)!u64 {
    return solve(allocator, lines, .{ .max_presses = 3 });
}

/// The screen shows at most four digits; presses that would overflow it
/// do nothing.
pub fn part2(
    allocator: std.mem.Allocator,
    lines: []const []const u8,
) (std.mem.Allocator.Error || Button.ParseError)!u64 {
    return solve(allocator, lines, .{ .max_value = 9999 });
}

test "button presses" {
    const p = struct {
        fn f(token: []const u8, value: u64) !?u64 {
            return (try Button.parse(token)).press(value);
        }
    }.f;

    try std.testing.expectEqual(3, try p("[3]", 0));
    try std.testing.expectEqual(33, try p("[3]", 3));
    try std.testing.expectEqual(0, try p("[*11]", 0));
    try std.testing.expectEqual(1353, try p("[*11]", 123));
    try std.testing.expectEqual(16, try p("[/7]", 118));
    try std.testing.expectEqual(2, try p("[/7]", 16));
    try std.testing.expectEqual(808, try p("[1->8]", 101));
    try std.testing.expectEqual(8, try p("[0->8]", 0));
    try std.testing.expectEqual(173, try p("[oct]", 123));
    try std.testing.expectEqual(255, try p("[oct]", 173));
    try std.testing.expectEqual(2, try p("[bksp]", 26));
    try std.testing.expectEqual(0, try p("[bksp]", 2));
    try std.testing.expectEqual(0, try p("[bksp]", 0));
}

test "aoc 2026 day 5 part 1" {
    const lines = [_][]const u8{"[9] [*9] [/2] [1->9] [oct] [bksp]"};
    try std.testing.expectEqual(4268, try part1(std.testing.allocator, &lines));
}

test "aoc 2026 day 5 part 2" {
    const lines = [_][]const u8{"[9] [*9] [/2] [1->9] [oct] [bksp]"};
    try std.testing.expectEqual(35332647, try part2(std.testing.allocator, &lines));
}
