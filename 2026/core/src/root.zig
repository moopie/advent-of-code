const std = @import("std");

pub fn readInputFile(
    io: std.Io,
    allocator: std.mem.Allocator,
    path: []const u8,
) std.Io.Dir.ReadFileAllocError![]u8 {
    return std.Io.Dir.cwd().readFileAlloc(
        io,
        path,
        allocator,
        .limited(10 * 1024 * 1024),
    );
}

test "readInputFile reads a file" {
    const contents = try readInputFile(std.testing.io, std.testing.allocator, "README.md");
    defer std.testing.allocator.free(contents);

    try std.testing.expect(std.mem.startsWith(u8, contents, "# core\n"));
}

