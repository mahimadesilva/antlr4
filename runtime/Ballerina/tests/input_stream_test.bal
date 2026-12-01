// Tests that InputStream behaves as Java's CodePointCharStream (CharStreams.fromString) does
// (PORTING.md D39). The expected values were printed by experiments/ref/IsCheck.java,
// 2026-12-01, over the same three code points, one of them outside the BMP.

import ballerina/test;

@test:Config {}
function inputStreamMatchesJava() {
    InputStream cs = newInputStream("a\u{1F600}b");
    test:assertEquals(cs.size(), 3);
    test:assertEquals(cs.LA(1), 0x61);
    test:assertEquals(cs.LA(0), 0);
    test:assertEquals(cs.LA(-1), -1);
    cs.consume();
    test:assertEquals(cs.LA(1), 0x1F600);
    test:assertEquals(cs.LA(-1), 0x61);
    test:assertEquals(cs.LA(3), -1);
    test:assertEquals(cs.getTextFromInterval(newInterval(0, 1)), "a\u{1F600}");
    test:assertEquals(cs.getTextFromInterval(newInterval(1, 10)), "\u{1F600}b");
    test:assertEquals(cs.getTextFromInterval(newInterval(5, 6)), "");
    test:assertEquals(cs.getTextFromInterval(newInterval(1, 0)), "");
    test:assertEquals(cs.getSourceName(), "<unknown>");
    test:assertEquals(cs.toString(), "a\u{1F600}b");

    cs.seek(3);
    error? e = trap cs.consume();
    test:assertTrue(e is error);
    if e is error {
        test:assertEquals(e.message(), "cannot consume EOF");
    }

    // Added after review R-12to13-3 (IsCheck.java prints the same).
    cs.seek(1);
    test:assertEquals(cs.index(), 1);
    test:assertEquals(cs.LA(1), 0x1F600);
    test:assertEquals(cs.LA(-100), -1);
    string|error bad = trap cs.getTextFromInterval(newInterval(2, 0));
    test:assertTrue(bad is error);

    InputStream empty = newInputStream("");
    test:assertEquals(empty.size(), 0);
    test:assertEquals(empty.LA(1), -1);
    test:assertEquals(empty.LA(-1), -1);
    test:assertEquals(empty.LA(0), 0);
    test:assertEquals(empty.getTextFromInterval(newInterval(0, -1)), "");
    test:assertEquals(empty.getTextFromInterval(newInterval(0, 0)), "");
    test:assertEquals(empty.toString(), "");
    error? e2 = trap empty.consume();
    test:assertTrue(e2 is error);

    // K26: the text between two tokens' character positions (Java: getText(Interval.of(
    // start.getStartIndex(), stop.getStopIndex()))).
    TokenSourceCharStreamPair src = new;
    src.charStream = cs;
    CommonToken t1 = newCommonToken(src, 1, 0, 1, 1);
    CommonToken t2 = newCommonToken(src, 1, 0, 2, 2);
    test:assertEquals(cs.getTextFromTokens(t1, t2), "\u{1F600}b");
    test:assertEquals(cs.getTextFromTokens((), t2), "");
}
