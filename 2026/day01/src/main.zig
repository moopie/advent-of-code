const std = @import("std");
const Io = std.Io;

const day01 = @import("day01");

const Entry = struct {
    number: i32,
    count: usize
};

fn moreFrequent(_: void, a: Entry, b: Entry) bool {
    if (a.count != b.count) return a.count > b.count;
    return a.number > b.number;
}

fn lessFrequent(_: void, a: Entry, b: Entry) bool {
    if (a.count != b.count) return a.count < b.count;
    return a.number < b.number;
}

pub fn main(init: std.process.Init) !void {
    const allocator = init.arena.allocator();

    const contents = try std.Io.Dir.cwd().readFileAlloc(
        init.io,
        "input.txt",
        allocator,
        .limited(10 * 1024 * 1024));

    var it = std.mem.splitScalar(u8, contents, '\n');
    var counts = std.AutoHashMap(i32, usize).init(allocator);
    defer counts.deinit();

    while (it.next()) |line| {
        if (line.len == 0) {
            continue;
        }
        if (std.fmt.parseInt(i32, line, 10)) |num| {
            const result = try counts.getOrPut(num);
            if (!result.found_existing) {
                result.value_ptr.* = 0;
            }
            result.value_ptr.* += 1;
        } else |err| {
            std.debug.print("err: {}\n", .{err});
        }
    }

    var ranked: std.ArrayList(Entry) = .empty;
    defer ranked.deinit(allocator);

    var cit = counts.iterator();
    while (cit.next()) |item| {
        try ranked.append(allocator, .{
            .number = item.key_ptr.*,
            .count = item.value_ptr.*,
        });
    }

    std.mem.sort(Entry, ranked.items, {}, moreFrequent);

    var mult:i32 = 0;
    for (ranked.items[0..@min(3, ranked.items.len)]) |n| {
        if (mult == 0) {
            mult += n.number;
        } else {
            mult *= n.number;
        }
    }
    std.debug.print("More frequent: {d}\n", .{mult});

    std.mem.sort(Entry, ranked.items, {}, lessFrequent);

    mult = 0;
    for (ranked.items[0..@min(3, ranked.items.len)]) |n| {
        if (mult == 0) {
            mult += n.number;
        } else {
            mult *= n.number;
        }
    }
    std.debug.print("Less frequent: {d}\n", .{mult});
}

test "simple test" {
}
