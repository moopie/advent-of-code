const std = @import("std");
const Io = std.Io;

const day02 = @import("day02");

const ring = [_]u8{'r', 'o', 'y', 'g', 'b', 'v'};

pub fn main(init: std.process.Init) !void {
    const allocator = init.arena.allocator();

    const contents = try Io.Dir.cwd().readFileAlloc(
        init.io,
        "input.txt",
        allocator,
        .limited(10 * 1024 * 1024));

    defer allocator.free(contents);

    const line = std.mem.trim(u8, contents, "\r\n");

    var steps: usize = 0;

    for (line) |c| {
        steps += 1;
        var current = ring[steps %  6];

        while (c != current) {
            steps += 1;
            current = ring[steps % 6];
        }

        std.debug.print("{c}\n", .{c});
    }

    std.debug.print("Total distance: {}\n", .{steps});
}

