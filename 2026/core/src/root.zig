const std = @import("std");

pub const ReadOptions = struct {
    path: []const u8 = "input.txt",
    max_bytes: usize = 10 * 1024 * 1024,
};

pub fn readInputFile(
    io: std.Io,
    allocator: std.mem.Allocator,
    options: ReadOptions,
) std.Io.Dir.ReadFileAllocError![]u8 {
    return std.Io.Dir.cwd().readFileAlloc(
        io,
        options.path,
        allocator,
        .limited(options.max_bytes),
    );
}

pub fn splitLines(
    allocator: std.mem.Allocator,
    contents: []const u8,
) std.mem.Allocator.Error![]const []const u8 {
    const trimmed = std.mem.trimEnd(u8, contents, "\n");
    var lines: std.ArrayList([]const u8) = .empty;
    errdefer lines.deinit(allocator);

    var it = std.mem.splitScalar(u8, trimmed, '\n');
    while (it.next()) |line| {
        try lines.append(allocator, line);
    }
    return lines.toOwnedSlice(allocator);
}

pub fn readInputLines(
    io: std.Io,
    allocator: std.mem.Allocator,
    options: ReadOptions,
) (std.Io.Dir.ReadFileAllocError || std.mem.Allocator.Error)![]const []const u8 {
    const contents = try readInputFile(io, allocator, options);
    return splitLines(allocator, contents);
}

test "splitLines splits on newline" {
    const lines = try splitLines(std.testing.allocator, "ab\ncd\n\nef\n");
    defer std.testing.allocator.free(lines);

    try std.testing.expectEqual(4, lines.len);
    try std.testing.expectEqualStrings("ab", lines[0]);
    try std.testing.expectEqualStrings("cd", lines[1]);
    try std.testing.expectEqualStrings("", lines[2]);
    try std.testing.expectEqualStrings("ef", lines[3]);
}

test "readInputFile reads a file" {
    const contents = try readInputFile(
        std.testing.io,
        std.testing.allocator,
        .{ .path = "README.md" },
    );
    defer std.testing.allocator.free(contents);

    try std.testing.expect(std.mem.startsWith(u8, contents, "# core\n"));
}

test "readInputLines reads and splits a file" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();

    const lines = try readInputLines(
        std.testing.io,
        arena.allocator(),
        .{ .path = "README.md" },
    );
    try std.testing.expectEqualStrings("# core", lines[0]);
}
