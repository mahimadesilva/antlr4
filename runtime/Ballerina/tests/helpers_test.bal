// Tests for the helpers with no Go counterpart (int32.bal, goutil.bal). Expected values come
// from Java (MurmurHash, experiment E1) and from the Go standard library's documented results.

import ballerina/test;

// Java MurmurHash.update/finish, written with the int32.bal helpers (as in experiment E1).
function testMurmurUpdate(int hash0, int value) returns int {
    int k = mul32(value, toInt32(0xCC9E2D51));
    k = shl32(k, 15) | ushr32(k, 17);
    k = mul32(k, 0x1B873593);
    int hash = hash0 ^ k;
    hash = shl32(hash, 13) | ushr32(hash, 19);
    return add32(mul32(hash, 5), toInt32(0xE6546B64));
}

function testMurmurFinish(int hash0, int numberOfWords) returns int {
    int hash = hash0 ^ mul32(numberOfWords, 4);
    hash = hash ^ ushr32(hash, 16);
    hash = mul32(hash, toInt32(0x85EBCA6B));
    hash = hash ^ ushr32(hash, 13);
    hash = mul32(hash, toInt32(0xC2B2AE35));
    return hash ^ ushr32(hash, 16);
}

function testMurmur(int[] data) returns int {
    int h = 0;
    foreach int v in data {
        h = testMurmurUpdate(h, v);
    }
    return testMurmurFinish(h, data.length());
}

@test:Config {}
function int32HelpersMatchJava() {
    test:assertEquals(toInt32(0x80000000), -2147483648);
    test:assertEquals(toInt32(-1), -1);
    test:assertEquals(mul32(0x7FFFFFFF, 0x7FFFFFFF), 1);
    test:assertEquals(mul32(toInt32(0xCC9E2D51), 123456789), -972122971);
    test:assertEquals(mul32(-1, -1), 1);
    test:assertEquals(add32(2147483647, 1), -2147483648);
    test:assertEquals(sub32(-2147483648, 1), 2147483647);
    test:assertEquals(shl32(1, 31), -2147483648);
    test:assertEquals(shl32(1, 32), 1);
    test:assertEquals(ushr32(-1, 28), 15);
    test:assertEquals(shr32(-1, 28), -1);
    test:assertEquals(shr32(0xFFFFFFFF, 28), -1);
    // inputs outside the Java int range: only the low 32 bits count, as with a Java (int) cast
    test:assertEquals(toInt32(int:MIN_VALUE), 0);
    test:assertEquals(toInt32(int:MAX_VALUE), -1);
    test:assertEquals(toInt32(0x180000000), -2147483648);
    test:assertEquals(add32(int:MAX_VALUE, 1), 0);
    test:assertEquals(shr32(int:MIN_VALUE, 1), 0);
    // shift counts are masked to 5 bits, so -1 means 31
    test:assertEquals(shl32(1, -1), -2147483648);
    test:assertEquals(ushr32(-1, 0), -1);
    // 16-bit split boundaries in mul32
    test:assertEquals(mul32(0xFFFFFFFF, 0xFFFFFFFF), 1);
    test:assertEquals(mul32(0x10000, 0x10000), 0);
    test:assertEquals(mul32(0xFFFF, 0x10001), -1);
}

@test:Config {}
function murmurMatchesJava() {
    test:assertEquals(testMurmur([]), 0);
    test:assertEquals(testMurmur([0]), 593689054);
    test:assertEquals(testMurmur([1]), -68075478);
    test:assertEquals(testMurmur([-1]), 1982413648);
    test:assertEquals(testMurmur([1, 2, 3]), -371750186);
    test:assertEquals(testMurmur([2147483647, -2147483648]), 1850551076);
    test:assertEquals(testMurmur([42, 7, 1000000, -5, 65535]), 1012444293);
}

@test:Config {}
function replaceAllMatchesGo() {
    test:assertEquals(replaceAll("a.b.c", ".", "::"), "a::b::c");
    test:assertEquals(replaceAll("aaa", "a", "b"), "bbb");
    test:assertEquals(replaceAll("aaaa", "aa", "b"), "bb");
    test:assertEquals(replaceAll("abc", "x", "y"), "abc");
    test:assertEquals(replaceAll("abc", "", "-"), "-a-b-c-");
    test:assertEquals(replaceAll("", "", "-"), "-");
    test:assertEquals(replaceAll("a\nb", "\n", "\\n"), "a\\nb");
    test:assertEquals(replaceAll("", "x", "y"), "");
    test:assertEquals(replaceAll("a\u{1F600}b", "", "-"), "-a-\u{1F600}-b-");
    test:assertEquals(replaceAll("a\u{1F600}b\u{1F600}", "\u{1F600}", "\u{E9}"), "a\u{E9}b\u{E9}");
}

class Plain {
}

class Named {
    final string name;

    function init(string name) {
        self.name = name;
    }

    public function toString() returns string {
        return "Named(" + self.name + ")";
    }
}

@test:Config {}
function sprintMatchesGo() {
    test:assertEquals(sprint(()), "<nil>");
    test:assertEquals(sprint(42), "42");
    test:assertEquals(sprint("s"), "s");
    test:assertEquals(sprint(true), "true");
    test:assertEquals(sprint(false), "false");
    test:assertEquals(sprint(error("boom")), "boom");
    // Go would print the struct ("&{}"); a known difference (PORTING.md section 3.4). Inside a
    // package, value:toString prefixes the module name (E32).
    test:assertEquals(sprint(new Plain()), "object antlr4:Plain");
    test:assertEquals(sprint(new Named("x")), "Named(x)");
    test:assertEquals(sprintSlice([1, 2, 3]), "[1 2 3]");
    test:assertEquals(sprintSlice(["a", "b"]), "[a b]");
    test:assertEquals(sprintSlice([]), "[]");
    test:assertEquals(sprint([[1, 2], [3]]), "[[1 2] [3]]");
    int[][] nested = [[1, 2], [3]];
    test:assertEquals(sprint(nested), "[[1 2] [3]]");
    string[] strs = ["a", "b"];
    test:assertEquals(sprint(strs), "[a b]");
    Named?[] withNil = [new Named("a"), ()];
    test:assertEquals(sprintSlice(withNil), "[Named(a) <nil>]");
}

type Pair record {|
    int key;
    string tag;
|};

@test:Config {}
function sortSliceIsStable() {
    Pair[] ps = [{key: 2, tag: "a"}, {key: 1, tag: "b"}, {key: 2, tag: "c"}, {key: 0, tag: "d"}, {key: 1, tag: "e"}];
    sortSlice(ps, function (any x, any y) returns boolean => (<Pair>x).key < (<Pair>y).key);
    string[] tags = from Pair p in ps select p.tag;
    test:assertEquals(tags, ["d", "b", "e", "a", "c"]);
    int[] empty = [];
    sortSlice(empty, function (any x, any y) returns boolean => <int>x < <int>y);
    test:assertEquals(empty, []);
}

@test:Config {}
function runeConversionsMatchGo() {
    test:assertEquals(stringFromRune(0x41), "A");
    test:assertEquals(stringFromRune(0x1F600), "\u{1F600}");
    test:assertEquals(stringFromRune(0xD800), "\u{FFFD}");
    test:assertEquals(stringFromRune(-1), "\u{FFFD}");
    test:assertEquals(stringFromRune(0x110000), "\u{FFFD}");
    test:assertEquals(stringFromRunes([0x61, 0x1F600, 0x62]), "a\u{1F600}b");
    test:assertEquals(stringFromRunes([0x61, 0xDFFF, 0x62]), "a\u{FFFD}b");
    test:assertEquals(stringFromRune(0), "\u{0}");
    test:assertEquals(stringFromRune(0xD7FF), "\u{D7FF}");
    test:assertEquals(stringFromRune(0xDFFF), "\u{FFFD}");
    test:assertEquals(stringFromRune(0xE000), "\u{E000}");
    test:assertEquals(stringFromRune(0x10FFFF), "\u{10FFFF}");
    // string:fromCodePointInt keeps only the low 32 bits (E32); these would otherwise give "A" and "\u{0}"
    test:assertEquals(stringFromRune(0x100000041), "\u{FFFD}");
    test:assertEquals(stringFromRune(int:MIN_VALUE), "\u{FFFD}");
    test:assertEquals(stringFromRunes([]), "");
    test:assertEquals(stringFromRunes([0x100000041]), "\u{FFFD}");
    test:assertEquals(stringFromRunes([0x61, int:MIN_VALUE]), "a\u{FFFD}");
}

@test:Config {}
function bitsMatchGo() {
    test:assertEquals(onesCount64(0), 0);
    test:assertEquals(onesCount64(0xFF), 8);
    test:assertEquals(onesCount64(-1), 64);
    test:assertEquals(onesCount64(int:MIN_VALUE), 1);
    test:assertEquals(trailingZeros64(0), 64);
    test:assertEquals(trailingZeros64(1), 0);
    test:assertEquals(trailingZeros64(8), 3);
    test:assertEquals(trailingZeros64(int:MIN_VALUE), 63);
}
