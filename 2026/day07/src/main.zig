const std = @import("std");
const core = @import("core");

const day07 = @import("day07");

pub fn main(init: std.process.Init) !void {
    const allocator: std.mem.Allocator = init.arena.allocator();
    const contents = try core.readInputFile(init.io, allocator, .{});
    const lines = try core.splitLines(allocator, contents);

    std.debug.print("part 1: {f}\n", .{try day07.part1(allocator, lines)});
}
