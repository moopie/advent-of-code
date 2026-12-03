const std = @import("std");
const Io = std.Io;

const Point = struct {
    x: isize,
    y: isize,
};

fn hasGuard(grid: []const []const u8, point: Point) bool {
    if (point.y < 0 or point.x < 0) return false;
    const y: usize = @intCast(point.y);
    const x: usize = @intCast(point.x);
    return y < grid.len and x < grid[y].len and grid[y][x] == '#';
}

fn comesBefore(a: Point, b: Point) bool {
    return a.y < b.y or (a.y == b.y and a.x < b.x);
}

pub fn main(init: std.process.Init) !void {
    const allocator = init.arena.allocator();
    const contents = try Io.Dir.cwd().readFileAlloc(
        init.io,
        "input.txt",
        allocator,
        .limited(10 * 1024 * 1024),
    );
    defer allocator.free(contents);

    const input = std.mem.trimEnd(u8, contents, "\r\n");
    var lines = std.mem.splitScalar(u8, input, '\n');

    const height = std.mem.count(u8, input, "\n") + 1;
    const grid = try allocator.alloc([]const u8, height);
    defer allocator.free(grid);

    for (grid) |*row| {
        row.* = std.mem.trimEnd(u8, lines.next().?, "\r");
    }

    var squares: usize = 0;
    var guards: std.ArrayList(Point) = .empty;
    defer guards.deinit(allocator);

    for (grid, 0..) |row, y| {
        for (row, 0..) |cell, x| {
            if (cell != '#') continue;
            try guards.append(allocator, .{ .x = @intCast(x), .y = @intCast(y) });

            // Treat this guard as the top-left corner. Each size is tried once.
            var size: usize = 1;
            while (size < grid.len - y and size < row.len - x) : (size += 1) {
                const bottom = grid[y + size];
                if (x + size >= bottom.len) continue;

                if (row[x + size] == '#' and
                    bottom[x] == '#' and
                    bottom[x + size] == '#')
                {
                    squares += 1;
                }
            }
        }
    }

    var rotated_squares: usize = 0;
    for (guards.items) |a| {
        for (guards.items) |b| {
            // Use a -> b as one side, then rotate that side 90 degrees.
            const dx = b.x - a.x;
            const dy = b.y - a.y;
            if (dx == 0 or dy == 0) continue;

            const c = Point{ .x = b.x - dy, .y = b.y + dx };
            const d = Point{ .x = a.x - dy, .y = a.y + dx };

            // The topmost (then leftmost) corner is counted only once.
            if (!comesBefore(a, b) or !comesBefore(a, c) or !comesBefore(a, d)) continue;
            if (hasGuard(grid, c) and hasGuard(grid, d)) rotated_squares += 1;
        }
    }

    std.debug.print("part1 {}\n", .{squares});
    std.debug.print("part2 {}\n", .{squares + rotated_squares});
}

