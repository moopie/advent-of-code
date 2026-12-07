const std = @import("std");
const core = @import("core");

const day07 = @import("day07");

pub fn main(init: std.process.Init) !void {
    const allocator: std.mem.Allocator = init.arena.allocator();
    const lines = try core.readInputLines(init.io, allocator, .{});

    std.debug.print("part 1: {f}\n", .{try day07.locate(allocator, lines, "SHOVEL")});
    std.debug.print("part 2: {f}\n", .{try day07.locate(allocator, lines, "X")});
}
