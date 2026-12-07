const std = @import("std");

pub const Point = struct {
    x: i64,
    y: i64,

    pub fn format(self: Point, writer: *std.Io.Writer) std.Io.Writer.Error!void {
        try writer.print("{d},{d}", .{ self.x, self.y });
    }
};

pub const Rule = union(enum) {
    at: Point,
    offset: struct { delta: Point, from: []const u8 },
    between: struct { a: []const u8, b: []const u8 },
};

pub const Error = std.mem.Allocator.Error ||
    std.fmt.ParseIntError ||
    error{ InvalidLine, Conflict, UnknownLocation };

pub const Instruction = struct {
    name: []const u8,
    rule: Rule,

    pub fn parse(raw: []const u8) Error!Instruction {
        const line = std.mem.trim(u8, raw, " \t\r");
        const sep = std.mem.indexOf(u8, line, " is ") orelse
            return error.InvalidLine;
        return .{ .name = line[0..sep], .rule = try parseRule(line[sep + 4 ..]) };
    }

    fn parseRule(rest: []const u8) Error!Rule {
        if (std.mem.startsWith(u8, rest, "at ")) {
            return .{ .at = try parsePoint(rest[3..]) };
        }
        if (std.mem.startsWith(u8, rest, "between ")) {
            const pair = rest["between ".len..];
            const and_at = std.mem.indexOf(u8, pair, " and ") orelse
                return error.InvalidLine;
            return .{ .between = .{
                .a = pair[0..and_at],
                .b = pair[and_at + 5 ..],
            } };
        }
        const from_at = std.mem.indexOf(u8, rest, " from ") orelse
            return error.InvalidLine;
        return .{ .offset = .{
            .delta = try parsePoint(rest[0..from_at]),
            .from = rest[from_at + 6 ..],
        } };
    }

    fn parsePoint(text: []const u8) Error!Point {
        const comma = std.mem.indexOfScalar(u8, text, ',') orelse
            return error.InvalidLine;
        // parseInt accepts both a leading '+' and '-'.
        return .{
            .x = try std.fmt.parseInt(i64, text[0..comma], 10),
            .y = try std.fmt.parseInt(i64, text[comma + 1 ..], 10),
        };
    }

    /// The location this rule gives, or null while its inputs are unknown
    /// (or the midpoint is not on a whole coordinate).
    fn apply(
        self: Instruction,
        known: *const std.StringHashMapUnmanaged(Point),
    ) ?Point {
        return switch (self.rule) {
            .at => |p| p,
            .offset => |o| {
                const base = known.get(o.from) orelse return null;
                return .{ .x = base.x + o.delta.x, .y = base.y + o.delta.y };
            },
            .between => |b| {
                const a = known.get(b.a) orelse return null;
                const c = known.get(b.b) orelse return null;
                return .{
                    .x = half(a.x + c.x) orelse return null,
                    .y = half(a.y + c.y) orelse return null,
                };
            },
        };
    }

    fn half(sum: i64) ?i64 {
        return if (@mod(sum, 2) == 0) @divExact(sum, 2) else null;
    }
};

/// Names may appear in several instructions, some of which reference
/// locations that are never defined. Apply every instruction until no new
/// location resolves, rejecting instructions that contradict each other.
pub fn locate(
    allocator: std.mem.Allocator,
    instructions: []const Instruction,
    name: []const u8,
) Error!Point {
    var known: std.StringHashMapUnmanaged(Point) = .empty;
    defer known.deinit(allocator);

    var changed = true;
    while (changed) {
        changed = false;
        for (instructions) |ins| {
            const point = ins.apply(&known) orelse continue;
            const entry = try known.getOrPut(allocator, ins.name);
            if (entry.found_existing) {
                if (!std.meta.eql(entry.value_ptr.*, point)) {
                    return error.Conflict;
                }
            } else {
                entry.value_ptr.* = point;
                changed = true;
            }
        }
    }
    return known.get(name) orelse error.UnknownLocation;
}

pub fn part1(
    allocator: std.mem.Allocator,
    lines: []const []const u8,
) Error!Point {
    var instructions: std.ArrayList(Instruction) = .empty;
    defer instructions.deinit(allocator);
    for (lines) |line| {
        if (std.mem.trim(u8, line, " \t\r").len == 0) continue;
        try instructions.append(allocator, try Instruction.parse(line));
    }
    return locate(allocator, instructions.items, "SHOVEL");
}

test "aoc 2026 day 7 part 1" {
    const lines = [_][]const u8{
        "A is at 10606,13707",
        "B is +17,-161 from A",
        "C is -91,+60 from D",
        "E is at 10379,13888",
        "G is +0,-0 from H",
        "SHOVEL is between F and C",
        "F is at 9960,13817",
        "D is between E and B",
    };
    try std.testing.expectEqual(
        Point{ .x = 10185, .y = 13797 },
        try part1(std.testing.allocator, &lines),
    );
}
