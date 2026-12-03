const std = @import("std");
const Io = std.Io;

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

    for (grid, 0..) |row, y| {
        for (row, 0..) |cell, x| {
            if (cell != '#') continue;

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

    std.debug.print("Squares: {}\n", .{squares});
}

