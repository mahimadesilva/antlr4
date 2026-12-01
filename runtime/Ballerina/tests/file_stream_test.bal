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
