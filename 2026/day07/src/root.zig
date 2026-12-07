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
    error{
        InvalidLine,
        /// Two instructions give the same location different coordinates.
        Conflict,
        /// The instructions do not pin this location down.
        Underdetermined,
        NotWholeCoordinate,
        UnknownLocation,
    };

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
};

/// One linear equation `sum(coef * location) = rhs` with integer
/// coefficients. The x and y axes share coefficients, so a row carries both
/// right-hand sides.
const Row = struct {
    terms: std.AutoArrayHashMapUnmanaged(u32, i128) = .empty,
    rhs: [2]i128 = .{ 0, 0 },

    fn deinit(self: *Row, allocator: std.mem.Allocator) void {
        self.terms.deinit(allocator);
    }

    fn addTerm(
        self: *Row,
        allocator: std.mem.Allocator,
        variable: u32,
        coef: i128,
    ) Error!void {
        if (coef == 0) return;
        const slot = try self.terms.getOrPut(allocator, variable);
        const sum = if (slot.found_existing)
            try std.math.add(i128, slot.value_ptr.*, coef)
        else
            coef;
        if (sum == 0) {
            _ = self.terms.swapRemove(variable);
        } else {
            slot.value_ptr.* = sum;
        }
    }

    /// Removes `variable` from `self` using `other`, which must contain it,
    /// by setting self = p * self - a * other where p and a are the
    /// variable's coefficients in `other` and `self`. Multiplying instead of
    /// dividing keeps every coefficient an integer.
    fn eliminate(
        self: *Row,
        allocator: std.mem.Allocator,
        variable: u32,
        other: *const Row,
    ) Error!void {
        const a = self.terms.get(variable) orelse return;
        const p = other.terms.get(variable).?;
        const mul = std.math.mul;

        for (self.terms.values()) |*v| v.* = try mul(i128, v.*, p);
        for (&self.rhs) |*r| r.* = try mul(i128, r.*, p);

        var it = other.terms.iterator();
        while (it.next()) |e| {
            try self.addTerm(allocator, e.key_ptr.*, -(try mul(i128, a, e.value_ptr.*)));
        }
        for (&self.rhs, other.rhs) |*r, o| {
            r.* = try std.math.sub(i128, r.*, try mul(i128, a, o));
        }
        self.reduce();
    }

    /// Divides the row by the gcd of all its numbers to keep them small.
    fn reduce(self: *Row) void {
        var g: u128 = 0;
        for (self.terms.values()) |v| g = std.math.gcd(g, @abs(v));
        for (self.rhs) |r| g = std.math.gcd(g, @abs(r));
        if (g <= 1) return;
        const d: i128 = @intCast(g);
        for (self.terms.values()) |*v| v.* = @divExact(v.*, d);
        for (&self.rhs) |*r| r.* = @divExact(r.*, d);
    }
};

/// Every instruction is a linear constraint between locations. Names may
/// have several instructions, and some reference names that are never
/// defined, so locations are found by solving the whole system rather than
/// by following definitions.
pub const System = struct {
    allocator: std.mem.Allocator,
    index: std.StringHashMapUnmanaged(u32) = .empty,
    /// Pivot row for each location. A pivot row mentions no other pivot
    /// location, so a location is solved once its row has a single term.
    pivots: std.ArrayList(?Row) = .empty,

    pub fn init(
        allocator: std.mem.Allocator,
        instructions: []const Instruction,
    ) Error!System {
        var self: System = .{ .allocator = allocator };
        errdefer self.deinit();
        for (instructions) |ins| try self.add(ins);
        return self;
    }

    pub fn deinit(self: *System) void {
        for (self.pivots.items) |*p| if (p.*) |*row| row.deinit(self.allocator);
        self.pivots.deinit(self.allocator);
        self.index.deinit(self.allocator);
    }

    pub fn locate(self: System, name: []const u8) Error!Point {
        const variable = self.index.get(name) orelse return error.UnknownLocation;
        const row = self.pivots.items[variable] orelse return error.Underdetermined;
        if (row.terms.count() != 1) return error.Underdetermined;
        // The row is c * location = rhs.
        const c = row.terms.values()[0];
        return .{ .x = try divide(row.rhs[0], c), .y = try divide(row.rhs[1], c) };
    }

    fn divide(n: i128, d: i128) Error!i64 {
        if (@rem(n, d) != 0) return error.NotWholeCoordinate;
        return std.math.cast(i64, @divExact(n, d)) orelse error.Overflow;
    }

    fn intern(self: *System, name: []const u8) Error!u32 {
        const entry = try self.index.getOrPut(self.allocator, name);
        if (!entry.found_existing) {
            entry.value_ptr.* = @intCast(self.pivots.items.len);
            try self.pivots.append(self.allocator, null);
        }
        return entry.value_ptr.*;
    }

    fn add(self: *System, ins: Instruction) Error!void {
        const gpa = self.allocator;
        var row: Row = .{};
        defer row.deinit(gpa);

        const target = try self.intern(ins.name);
        switch (ins.rule) {
            .at => |p| {
                try row.addTerm(gpa, target, 1);
                row.rhs = .{ p.x, p.y };
            },
            .offset => |o| {
                try row.addTerm(gpa, target, 1);
                try row.addTerm(gpa, try self.intern(o.from), -1);
                row.rhs = .{ o.delta.x, o.delta.y };
            },
            .between => |b| {
                try row.addTerm(gpa, target, 2);
                try row.addTerm(gpa, try self.intern(b.a), -1);
                try row.addTerm(gpa, try self.intern(b.b), -1);
            },
        }

        // Substitute existing pivots. Pivot rows only mention non-pivot
        // locations besides their own, so one pass leaves none behind.
        const present = try gpa.dupe(u32, row.terms.keys());
        defer gpa.free(present);
        for (present) |v| {
            const pivot = &(self.pivots.items[v] orelse continue);
            try row.eliminate(gpa, v, pivot);
        }

        if (row.terms.count() == 0) {
            if (row.rhs[0] != 0 or row.rhs[1] != 0) return error.Conflict;
            return; // redundant instruction
        }

        const pivot_var = row.terms.keys()[0];
        for (self.pivots.items) |*p| {
            const other = &(p.* orelse continue);
            try other.eliminate(gpa, pivot_var, &row);
        }
        self.pivots.items[pivot_var] = row;
        row = .{};
    }
};

/// Coordinates of the location called `name`: SHOVEL for part 1, X for
/// part 2.
pub fn locate(
    allocator: std.mem.Allocator,
    lines: []const []const u8,
    name: []const u8,
) Error!Point {
    var instructions: std.ArrayList(Instruction) = .empty;
    defer instructions.deinit(allocator);
    for (lines) |line| {
        if (std.mem.trim(u8, line, " \t\r").len == 0) continue;
        try instructions.append(allocator, try Instruction.parse(line));
    }
    var system = try System.init(allocator, instructions.items);
    defer system.deinit();
    return system.locate(name);
}

const example = [_][]const u8{
    "A is at 10606,13707",
    "B is +17,-161 from A",
    "C is -91,+60 from D",
    "E is at 10379,13888",
    "G is +0,-0 from H",
    "SHOVEL is between F and C",
    "F is at 9960,13817",
    "D is between E and B",
};

test "aoc 2026 day 7 part 1" {
    try std.testing.expectEqual(
        Point{ .x = 10185, .y = 13797 },
        try locate(std.testing.allocator, &example, "SHOVEL"),
    );
}

test "G and H are only known relative to each other" {
    try std.testing.expectError(
        error.Underdetermined,
        locate(std.testing.allocator, &example, "G"),
    );
}

test "X found through undefined locations" {
    // Neither U nor V is defined, and no single instruction resolves
    // either, but together they pin U at 3,4 (and V at 7,6).
    const lines = [_][]const u8{
        "X is +0,+1 from U",
        "M is between U and V",
        "M is at 5,5",
        "V is +4,+2 from U",
    };
    try std.testing.expectEqual(
        Point{ .x = 3, .y = 5 },
        try locate(std.testing.allocator, &lines, "X"),
    );
}

test "contradicting instructions" {
    const lines = [_][]const u8{
        "A is at 1,1",
        "B is +1,+0 from A",
        "B is at 5,5",
    };
    try std.testing.expectError(
        error.Conflict,
        locate(std.testing.allocator, &lines, "B"),
    );
}
