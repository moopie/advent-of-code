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

  const line = contents[0..std.mem.trimEnd(u8, contents, "\r\n").len];


    var steps: usize = 0;

    for (line) |c| {
        steps += 1;
        var current = ring[steps %  6];

        while (c != current) {
            steps += 1;
            current = ring[steps % 6];
        }
    }

    std.debug.print("Total distance: {}\n", .{steps});

    const order: []const u8 = "rvbgo";

    std.mem.sort(u8, line, order, struct {
        fn lessThan(colors: []const u8, a: u8, b: u8) bool {
            return std.mem.indexOfScalar(u8, colors, a).? <
                std.mem.indexOfScalar(u8, colors, b).?;
        }
    }.lessThan);

    steps = 0;

    for (line) |c| {
        steps += 1;
        var current = ring[steps %  6];

        while (c != current) {
            steps += 1;
            current = ring[steps % 6];
        }
    }

    std.debug.print("Total distance part 2: {}\n", .{steps});
}

