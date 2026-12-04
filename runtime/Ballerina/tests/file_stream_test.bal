// Tests newFileStream (PORTING.md D41): its source name, and Java's decoding of malformed
// UTF-8 (K43) and read errors (K44). The expected code points are Java's
// CharStreams.fromFileName results (PORTING_REVIEW_Q21.md, re-checked in E36).

import ballerina/file;
import ballerina/io;
import ballerina/test;

function fileStreamFrom(byte[] content) returns FileStream|error {
    string dir = check file:createTempDir();
    string path = check file:joinPath(dir, "input.txt");
    check io:fileWriteBytes(path, content);
    // newFileStream reads the whole file, so the folder can go at once (review R-12to13-3).
    FileStream|error fs = newFileStream(path);
    check file:remove(dir, file:RECURSIVE);
    return fs;
}

@test:Config {}
function fileStreamMatchesJava() returns error? {
    FileStream fs = check fileStreamFrom([0x61, 0xF0, 0x9F, 0x98, 0x80, 0x62]);
    test:assertEquals(fs.size(), 3);
    test:assertEquals(fs.LA(2), 0x1F600);
    test:assertEquals(fs.toString(), "a\u{1F600}b");
    test:assertTrue(fs.getSourceName().endsWith("input.txt"));

    // K43: one U+FFFD per malformed sequence, as in Java; Go gives one per byte.
    test:assertEquals((check fileStreamFrom([0x61, 0xE2, 0x82, 0x62])).toString(), "a\u{FFFD}b");
    test:assertEquals((check fileStreamFrom([0x61, 0xED, 0xA0, 0x80, 0x62])).toString(), "a\u{FFFD}b");
    test:assertEquals((check fileStreamFrom([0x61, 0xF0, 0x9F, 0x98])).toString(), "a\u{FFFD}");
    // An empty file (Java: size 0, LA(1) -1).
    FileStream empty = check fileStreamFrom([]);
    test:assertEquals(empty.size(), 0);
    test:assertEquals(empty.LA(1), -1);
    // A UTF-8 BOM is kept as U+FEFF, as in Java and Go.
    test:assertEquals((check fileStreamFrom([0xEF, 0xBB, 0xBF, 0x68])).LA(1), 0xFEFF);

    // K44: a file that can't be read is an error, as Java's IOException.
    FileStream|error missing = newFileStream("no/such/file.txt");
    test:assertTrue(missing is error);
}

// E53: newFileStream keeps every line end, as Java's CharStreams.fromFileName and Go's
// NewFileStream do, and decodes every branch of the JVM's UTF-8 decoder as Java does. The
// expected code points are experiments/ref/FileStreamCheck.java's output.
@test:Config {}
function fileStreamDecodesAsJava() returns error? {
    [string, byte[], int[]][] cases = [
        ["lfEnd", [0x61, 0x62, 0x0A], [0x61, 0x62, 0xA]],
        ["lfLf", [0x61, 0x62, 0x0A, 0x0A], [0x61, 0x62, 0xA, 0xA]],
        ["crlf", [0x61, 0x62, 0x0D, 0x0A], [0x61, 0x62, 0xD, 0xA]],
        ["crEnd", [0x61, 0x62, 0x0D], [0x61, 0x62, 0xD]],
        ["onlyLf", [0x0A], [0xA]],
        ["mixed", [0x61, 0x0D, 0x62, 0x0D, 0x0A, 0x0D, 0x0A], [0x61, 0xD, 0x62, 0xD, 0xA, 0xD, 0xA]],
        ["emoji", [0x61, 0xF0, 0x9F, 0x98, 0x80, 0x62], [0x61, 0x1F600, 0x62]],
        ["trunc3Mid", [0x61, 0xE2, 0x82, 0x62], [0x61, 0xFFFD, 0x62]],
        ["surrogate", [0x61, 0xED, 0xA0, 0x80, 0x62], [0x61, 0xFFFD, 0x62]],
        ["trunc4End", [0x61, 0xF0, 0x9F, 0x98], [0x61, 0xFFFD]],
        ["empty", [], []],
        ["bom", [0xEF, 0xBB, 0xBF, 0x68], [0xFEFF, 0x68]],
        ["twoByte", [0xC3, 0xA9, 0xDF, 0xBF], [0xE9, 0x7FF]],
        ["c0", [0xC0, 0x80, 0x61], [0xFFFD, 0xFFFD, 0x61]],
        ["c1", [0xC1, 0xBF], [0xFFFD, 0xFFFD]],
        ["loneCont", [0x80, 0xBF, 0x61], [0xFFFD, 0xFFFD, 0x61]],
        ["badCont2", [0xC3, 0x41], [0xFFFD, 0x41]],
        ["trunc2End", [0x61, 0xC3], [0x61, 0xFFFD]],
        ["e0Valid", [0xE0, 0xA0, 0x80], [0x800]],
        ["e0Overlong", [0xE0, 0x80, 0x80, 0x61], [0xFFFD, 0xFFFD, 0xFFFD, 0x61]],
        ["e0Overlong9F", [0xE0, 0x9F, 0xBF, 0x61], [0xFFFD, 0xFFFD, 0xFFFD, 0x61]],
        ["badCont3Second", [0xE2, 0x41, 0x42], [0xFFFD, 0x41, 0x42]],
        ["badCont3Third", [0xE2, 0x82, 0x41], [0xFFFD, 0x41]],
        ["surrogateLow", [0xED, 0xB0, 0x80], [0xFFFD]],
        ["edValid", [0xED, 0x9F, 0xBF, 0xEE, 0x80, 0x80], [0xD7FF, 0xE000]],
        ["trunc3End1", [0x61, 0xE2], [0x61, 0xFFFD]],
        ["trunc3End2", [0x61, 0xE2, 0x82], [0x61, 0xFFFD]],
        ["trunc3EndBad", [0x61, 0xE0, 0x80], [0x61, 0xFFFD, 0xFFFD]],
        ["trunc3EndBadCont", [0x61, 0xE2, 0x41], [0x61, 0xFFFD, 0x41]],
        ["fourByteMax", [0xF4, 0x8F, 0xBF, 0xBF], [0x10FFFF]],
        ["f0Overlong", [0xF0, 0x80, 0x80, 0x80, 0x61], [0xFFFD, 0xFFFD, 0xFFFD, 0xFFFD, 0x61]],
        ["f0Overlong8F", [0xF0, 0x8F, 0xBF, 0xBF], [0xFFFD, 0xFFFD, 0xFFFD, 0xFFFD]],
        ["f4Above", [0xF4, 0x90, 0x80, 0x80, 0x61], [0xFFFD, 0xFFFD, 0xFFFD, 0xFFFD, 0x61]],
        ["f5", [0xF5, 0x80, 0x80, 0x80, 0x61], [0xFFFD, 0xFFFD, 0xFFFD, 0xFFFD, 0x61]],
        ["f7Short", [0xF7, 0x80], [0xFFFD, 0xFFFD]],
        ["f8", [0xF8, 0x61], [0xFFFD, 0x61]],
        ["ff", [0xFF, 0xFE], [0xFFFD, 0xFFFD]],
        ["badCont4Second", [0xF0, 0x41, 0x42, 0x43], [0xFFFD, 0x41, 0x42, 0x43]],
        ["badCont4Third", [0xF0, 0x9F, 0x41, 0x42], [0xFFFD, 0x41, 0x42]],
        ["badCont4Fourth", [0xF0, 0x9F, 0x98, 0x41], [0xFFFD, 0x41]],
        ["trunc4End1", [0x61, 0xF0], [0x61, 0xFFFD]],
        ["trunc4End2", [0x61, 0xF0, 0x9F], [0x61, 0xFFFD]],
        ["trunc4EndBad2", [0xF4, 0x90], [0xFFFD, 0xFFFD]],
        ["trunc4EndBad3", [0xF0, 0x9F, 0x41], [0xFFFD, 0x41]],
        ["trunc4EndF5", [0xF5, 0x80], [0xFFFD, 0xFFFD]]
    ];
    foreach [string, byte[], int[]] [name, content, expected] in cases {
        FileStream fs = check fileStreamFrom(content);
        test:assertEquals(fs.base.data, expected, name);
        test:assertEquals(fs.size(), expected.length(), name);
        test:assertEquals(decodeUtf8(content), expected, name + " (decodeUtf8)");
    }

    // Java decodes 4096 bytes at a time; a sequence across that boundary decodes as in one
    // buffer (Java: size 4096 and these last three code points).
    [string, byte[], int[]][] split = [
        ["splitValid", [0xF0, 0x9F, 0x98, 0x80, 0x62], [0x61, 0x1F600, 0x62]],
        ["splitMalformed", [0xE2, 0x82, 0x62], [0x61, 0xFFFD, 0x62]],
        ["splitSurrogate", [0xED, 0xA0, 0x80, 0x62], [0x61, 0xFFFD, 0x62]]
    ];
    foreach [string, byte[], int[]] [name, tail, expected] in split {
        byte[] content = [];
        foreach int _ in 0 ..< 4094 {
            content.push(0x61);
        }
        content.push(...tail);
        FileStream fs = check fileStreamFrom(content);
        test:assertEquals(fs.size(), 4096, name);
        test:assertEquals(fs.base.data.slice(4093), expected, name);
    }
}
