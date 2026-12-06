const std = @import("std");
const core = @import("core");

const day04 = @import("day04");

pub fn main(init: std.process.Init) !void {
    const allocator: std.mem.Allocator = init.arena.allocator();
    const contents = try core.readInputFile(init.io, allocator, "input.txt");
    const lines = try core.splitLines(allocator, contents);

    std.debug.print("part 1: {d}\n", .{try day04.part1(allocator, lines)});
    std.debug.print("part 2: {d}\n", .{try day04.part2(allocator, lines)});
}
