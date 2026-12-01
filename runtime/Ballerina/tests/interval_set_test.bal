// Tests that the ported IntervalSet matches Java's (PORTING.md D30). Each expected value was
// printed by Java's org.antlr.v4.runtime.misc.IntervalSet running the same operations
// (2026-12-01); the Java equivalent is noted where the API differs.

import ballerina/test;

function ivs(int[][] ranges) returns IntervalSet {
    IntervalSet s = newIntervalSet();
    foreach int[] r in ranges {
        if r.length() == 1 {
            s.addOne(r[0]);
        } else {
            s.addRange(r[0], r[1]);
        }
    }
    return s;
}

@test:Config {}
function intervalSetAddMatchesJava() {
    IntervalSet s = ivs([[5], [1], [3]]);
    test:assertEquals(s.toString(), "{1, 3, 5}");
    s.addOne(2);
    test:assertEquals(s.toString(), "{1..3, 5}");
    s.addOne(4);
    test:assertEquals(s.toString(), "{1..5}");

    test:assertEquals(ivs([[10, 20], [30, 40], [50, 60], [15, 55]]).toString(), "{10..60}");
    test:assertEquals(ivs([[1, 3], [7, 9], [4, 6]]).toString(), "{1..9}");
    s = ivs([[10, 20], [1, 3], [5]]);
    test:assertEquals(s.toString(), "{1..3, 5, 10..20}");
    s.addRange(5, 3);
    test:assertEquals(s.toString(), "{1..3, 5, 10..20}");
    s.addRange(10, 20);
    test:assertEquals(s.toString(), "{1..3, 5, 10..20}");
    s.addRange(21, 25);
    test:assertEquals(s.toString(), "{1..3, 5, 10..25}");
}

@test:Config {}
function intervalSetRemoveMatchesJava() {
    test:assertEquals(ivs([[3, 5], [8], [10, 12]]).complement(1, 15).toString(), "{1..2, 6..7, 9, 13..15}");
    test:assertEquals(ivs([[0, 2], [14, 20]]).complement(1, 15).toString(), "{3..13}");
    test:assertEquals(ivs([[2, 3], [5, 6], [8, 9]]).complement(0, 10).toString(), "{0..1, 4, 7, 10}");
    test:assertEquals(newIntervalSet().complement(1, 5).toString(), "{1..5}");

    // Java: set.subtract(IntervalSet.of(a, b))
    IntervalSet s = ivs([[1, 3], [5, 7], [9, 11]]);
    s.removeRange(newInterval(2, 11));
    test:assertEquals(s.toString(), "{1, 11}");
    s = ivs([[1, 3], [5, 7], [9, 11]]);
    s.removeRange(newInterval(0, 21));
    test:assertEquals(s.toString(), "{}");
    s = ivs([[1, 10]]);
    s.removeRange(newInterval(4, 7));
    test:assertEquals(s.toString(), "{1..3, 7..10}");

    // Java: set.remove(el)
    s = ivs([[1, 10]]);
    s.removeOne(5);
    test:assertEquals(s.toString(), "{1..4, 6..10}");
    s.removeOne(1);
    test:assertEquals(s.toString(), "{2..4, 6..10}");
    s.removeOne(10);
    test:assertEquals(s.toString(), "{2..4, 6..9}");
    s.removeOne(3);
    test:assertEquals(s.toString(), "{2, 4, 6..9}");
    s.removeOne(2);
    test:assertEquals(s.toString(), "{4, 6..9}");
    s.removeOne(100);
    test:assertEquals(s.toString(), "{4, 6..9}");
}

@test:Config {}
function intervalSetStringsMatchJava() {
    test:assertEquals(newIntervalSet().toString(), "{}");
    test:assertEquals(ivs([[7]]).toString(), "7");
    test:assertEquals(ivs([[1, 5]]).toString(), "{1..5}");
    test:assertEquals(ivs([[-1]]).toString(), "<EOF>");
    test:assertEquals(ivs([[-1], [3]]).toString(), "{<EOF>, 3}");

    // Java: toString(true)
    test:assertEquals(ivs([[97, 99], [120]]).stringVerbose((), (), true), "{'a'..'c', 'x'}");
    test:assertEquals(ivs([[97]]).stringVerbose((), (), true), "'a'");
    test:assertEquals(ivs([[97, 98]]).stringVerbose((), (), true), "{'a'..'b'}");

    // Java: toString(new VocabularyImpl({null, "'+'", null, null}, {null, null, "ID", null}))
    string[] literalNames = ["", "'+'", "", ""];
    string[] symbolicNames = ["", "", "ID", ""];
    test:assertEquals(ivs([[-1], [1, 4]]).stringVerbose(literalNames, symbolicNames, false), "{<EOF>, '+', ID, 3, 4}");
    test:assertEquals(ivs([[2]]).stringVerbose(literalNames, symbolicNames, false), "ID");
    test:assertEquals(ivs([[-2]]).stringVerbose(literalNames, symbolicNames, false), "<EPSILON>");
}

// Cases added after review R-2to11-1 and R-2to11-10.
@test:Config {}
function intervalSetEdgeCasesMatchJava() {
    // Java: IntervalSet.of(1, 9).subtract(IntervalSet.of(5, 4)), and of(5, 2)
    IntervalSet s = ivs([[1, 9]]);
    s.removeRange(newInterval(5, 5));
    test:assertEquals(s.toString(), "{1..9}");
    s.removeRange(newInterval(5, 3));
    test:assertEquals(s.toString(), "{1..9}");

    s = ivs([[7]]);
    s.removeOne(7);
    test:assertEquals(s.toString(), "{}");

    test:assertEquals(ivs([[-1]]).stringVerbose((), (), true), "<EOF>");
    test:assertEquals(ivs([[0x1F600]]).stringVerbose((), (), true), "'\u{1F600}'");
    test:assertEquals(ivs([[0x10000, 0x10002]]).stringVerbose((), (), true), "{'\u{10000}'..'\u{10002}'}");

    // Java: new VocabularyImpl({null, "'+'"}, null) and new VocabularyImpl(null, {null, "A", "B"})
    test:assertEquals(ivs([[1, 2]]).stringVerbose(["", "'+'"], (), false), "{'+', 2}");
    test:assertEquals(ivs([[1, 3]]).stringVerbose((), ["", "A", "B"], false), "{A, B, 3}");
    test:assertEquals(ivs([[-5]]).stringVerbose(["", "'+'", "", ""], ["", "", "ID", ""], false), "-5");
}

@test:Config {}
function intervalSetReadOnlyMatchesJava() {
    IntervalSet s = ivs([[1, 3]]);
    s.readOnly = true;
    error? e = trap s.addOne(9);
    test:assertTrue(e is error);
    if e is error {
        test:assertEquals(e.message(), "can't alter readonly IntervalSet");
    }
}
