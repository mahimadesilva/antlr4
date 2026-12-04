import ballerina/test;

// D197: the rewriter against Java's TokenStreamRewriter. The cases and expected texts are
// those of runtime-testsuite/test/org/antlr/v4/test/runtime/java/api/TestTokenStreamRewriter.java
// whose input the lexer double of tests/lexer_test.bal can read (one token per character; the
// two "x = 3 * 0;" cases need spaces and '+', which the double skips or merges). The double's
// token type is the code point, so the messages show <97>, <98>, <99> where Java's test,
// whose lexer has A=1, B=2, C=3, shows <1>, <2>, <3>.

type RewriteCase record {|
    string name;
    string input;
    (function (TokenStreamRewriter r) returns ()) ops;
    string expected;
|};

function rewriterFor(string input) returns TokenStreamRewriter {
    CommonTokenStream s = tokenStream(input, 0);
    s.fill();
    return newTokenStreamRewriter(s);
}

function rewriteResult(string input, function (TokenStreamRewriter r) returns () ops) returns string {
    TokenStreamRewriter r = rewriterFor(input);
    ops(r);
    string|error result = trap r.getTextDefault();
    return result is error ? "ERROR " + result.message() : result;
}

function javaRewriteCases() returns RewriteCase[] {
    return [
        {name: "InsertBeforeIndex0", input: "abc", ops: r => r.insertBeforeDefault(0, "0"), expected: "0abc"},
        {name: "InsertAfterLastIndex", input: "abc", ops: r => r.insertAfterDefault(2, "x"), expected: "abcx"},
        {
            name: "2InsertBeforeAfterMiddleIndex",
            input: "abc",
            ops: function(TokenStreamRewriter r) {
                r.insertBeforeDefault(1, "x");
                r.insertAfterDefault(1, "x");
            },
            expected: "axbxc"
        },
        {name: "ReplaceIndex0", input: "abc", ops: r => r.replaceDefaultPos(0, "x"), expected: "xbc"},
        {name: "ReplaceLastIndex", input: "abc", ops: r => r.replaceDefaultPos(2, "x"), expected: "abx"},
        {name: "ReplaceMiddleIndex", input: "abc", ops: r => r.replaceDefaultPos(1, "x"), expected: "axc"},
        {
            name: "2ReplaceMiddleIndex",
            input: "abc",
            ops: function(TokenStreamRewriter r) {
                r.replaceDefaultPos(1, "x");
                r.replaceDefaultPos(1, "y");
            },
            expected: "ayc"
        },
        {
            name: "2ReplaceMiddleIndex1InsertBefore",
            input: "abc",
            ops: function(TokenStreamRewriter r) {
                r.insertBeforeDefault(0, "_");
                r.replaceDefaultPos(1, "x");
                r.replaceDefaultPos(1, "y");
            },
            expected: "_ayc"
        },
        {
            name: "ReplaceThenDeleteMiddleIndex",
            input: "abc",
            ops: function(TokenStreamRewriter r) {
                r.replaceDefaultPos(1, "x");
                r.deleteDefaultPos(1);
            },
            expected: "ac"
        },
        {
            name: "InsertInPriorReplace",
            input: "abc",
            ops: function(TokenStreamRewriter r) {
                r.replaceDefault(0, 2, "x");
                r.insertBeforeDefault(1, "0");
            },
            expected: "ERROR insert op <InsertBeforeOp@[@1,1:1='b',<98>,1:1]:\"0\"> within boundaries of previous <ReplaceOp@[@0,0:0='a',<97>,1:0]..[@2,2:2='c',<99>,1:2]:\"x\">"
        },
        {
            name: "InsertThenReplaceSameIndex",
            input: "abc",
            ops: function(TokenStreamRewriter r) {
                r.insertBeforeDefault(0, "0");
                r.replaceDefaultPos(0, "x");
            },
            expected: "0xbc"
        },
        {
            name: "2InsertMiddleIndex",
            input: "abc",
            ops: function(TokenStreamRewriter r) {
                r.insertBeforeDefault(1, "x");
                r.insertBeforeDefault(1, "y");
            },
            expected: "ayxbc"
        },
        {
            name: "2InsertThenReplaceIndex0",
            input: "abc",
            ops: function(TokenStreamRewriter r) {
                r.insertBeforeDefault(0, "x");
                r.insertBeforeDefault(0, "y");
                r.replaceDefaultPos(0, "z");
            },
            expected: "yxzbc"
        },
        {
            name: "ReplaceThenInsertBeforeLastIndex",
            input: "abc",
            ops: function(TokenStreamRewriter r) {
                r.replaceDefaultPos(2, "x");
                r.insertBeforeDefault(2, "y");
            },
            expected: "abyx"
        },
        {
            name: "InsertThenReplaceLastIndex",
            input: "abc",
            ops: function(TokenStreamRewriter r) {
                r.insertBeforeDefault(2, "y");
                r.replaceDefaultPos(2, "x");
            },
            expected: "abyx"
        },
        {
            name: "ReplaceThenInsertAfterLastIndex",
            input: "abc",
            ops: function(TokenStreamRewriter r) {
                r.replaceDefaultPos(2, "x");
                r.insertAfterDefault(2, "y");
            },
            expected: "abxy"
        },
        {
            name: "ReplaceRangeThenInsertAtLeftEdge",
            input: "abcccba",
            ops: function(TokenStreamRewriter r) {
                r.replaceDefault(2, 4, "x");
                r.insertBeforeDefault(2, "y");
            },
            expected: "abyxba"
        },
        {
            name: "ReplaceRangeThenInsertAtRightEdge",
            input: "abcccba",
            ops: function(TokenStreamRewriter r) {
                r.replaceDefault(2, 4, "x");
                r.insertBeforeDefault(4, "y");
            },
            expected: "ERROR insert op <InsertBeforeOp@[@4,4:4='c',<99>,1:4]:\"y\"> within boundaries of previous <ReplaceOp@[@2,2:2='c',<99>,1:2]..[@4,4:4='c',<99>,1:4]:\"x\">"
        },
        {
            name: "ReplaceRangeThenInsertAfterRightEdge",
            input: "abcccba",
            ops: function(TokenStreamRewriter r) {
                r.replaceDefault(2, 4, "x");
                r.insertAfterDefault(4, "y");
            },
            expected: "abxyba"
        },
        {name: "ReplaceAll", input: "abcccba", ops: r => r.replaceDefault(0, 6, "x"), expected: "x"},
        {
            name: "ReplaceThenReplaceSuperset",
            input: "abcccba",
            ops: function(TokenStreamRewriter r) {
                r.replaceDefault(2, 4, "xyz");
                r.replaceDefault(3, 5, "foo");
            },
            expected: "ERROR replace op boundaries of <ReplaceOp@[@3,3:3='c',<99>,1:3]..[@5,5:5='b',<98>,1:5]:\"foo\"> overlap with previous <ReplaceOp@[@2,2:2='c',<99>,1:2]..[@4,4:4='c',<99>,1:4]:\"xyz\">"
        },
        {
            name: "ReplaceThenReplaceLowerIndexedSuperset",
            input: "abcccba",
            ops: function(TokenStreamRewriter r) {
                r.replaceDefault(2, 4, "xyz");
                r.replaceDefault(1, 3, "foo");
            },
            expected: "ERROR replace op boundaries of <ReplaceOp@[@1,1:1='b',<98>,1:1]..[@3,3:3='c',<99>,1:3]:\"foo\"> overlap with previous <ReplaceOp@[@2,2:2='c',<99>,1:2]..[@4,4:4='c',<99>,1:4]:\"xyz\">"
        },
        {
            name: "ReplaceSingleMiddleThenOverlappingSuperset",
            input: "abcba",
            ops: function(TokenStreamRewriter r) {
                r.replaceDefault(2, 2, "xyz");
                r.replaceDefault(0, 3, "foo");
            },
            expected: "fooa"
        },
        {
            name: "CombineInserts",
            input: "abc",
            ops: function(TokenStreamRewriter r) {
                r.insertBeforeDefault(0, "x");
                r.insertBeforeDefault(0, "y");
            },
            expected: "yxabc"
        },
        {
            name: "Combine3Inserts",
            input: "abc",
            ops: function(TokenStreamRewriter r) {
                r.insertBeforeDefault(1, "x");
                r.insertBeforeDefault(0, "y");
                r.insertBeforeDefault(1, "z");
            },
            expected: "yazxbc"
        },
        {
            name: "CombineInsertOnLeftWithReplace",
            input: "abc",
            ops: function(TokenStreamRewriter r) {
                r.replaceDefault(0, 2, "foo");
                r.insertBeforeDefault(0, "z");
            },
            expected: "zfoo"
        },
        {
            name: "CombineInsertOnLeftWithDelete",
            input: "abc",
            ops: function(TokenStreamRewriter r) {
                r.deleteDefault(0, 2);
                r.insertBeforeDefault(0, "z");
            },
            expected: "z"
        },
        {
            name: "DisjointInserts",
            input: "abc",
            ops: function(TokenStreamRewriter r) {
                r.insertBeforeDefault(1, "x");
                r.insertBeforeDefault(2, "y");
                r.insertBeforeDefault(0, "z");
            },
            expected: "zaxbyc"
        },
        {
            name: "OverlappingReplace",
            input: "abcc",
            ops: function(TokenStreamRewriter r) {
                r.replaceDefault(1, 2, "foo");
                r.replaceDefault(0, 3, "bar");
            },
            expected: "bar"
        },
        {
            name: "OverlappingReplace2",
            input: "abcc",
            ops: function(TokenStreamRewriter r) {
                r.replaceDefault(0, 3, "bar");
                r.replaceDefault(1, 2, "foo");
            },
            expected: "ERROR replace op boundaries of <ReplaceOp@[@1,1:1='b',<98>,1:1]..[@2,2:2='c',<99>,1:2]:\"foo\"> overlap with previous <ReplaceOp@[@0,0:0='a',<97>,1:0]..[@3,3:3='c',<99>,1:3]:\"bar\">"
        },
        {
            name: "OverlappingReplace3",
            input: "abcc",
            ops: function(TokenStreamRewriter r) {
                r.replaceDefault(1, 2, "foo");
                r.replaceDefault(0, 2, "bar");
            },
            expected: "barc"
        },
        {
            name: "OverlappingReplace4",
            input: "abcc",
            ops: function(TokenStreamRewriter r) {
                r.replaceDefault(1, 2, "foo");
                r.replaceDefault(1, 3, "bar");
            },
            expected: "abar"
        },
        {
            name: "DropIdenticalReplace",
            input: "abcc",
            ops: function(TokenStreamRewriter r) {
                r.replaceDefault(1, 2, "foo");
                r.replaceDefault(1, 2, "foo");
            },
            expected: "afooc"
        },
        {
            name: "DropPrevCoveredInsert",
            input: "abc",
            ops: function(TokenStreamRewriter r) {
                r.insertBeforeDefault(1, "foo");
                r.replaceDefault(1, 2, "foo");
            },
            expected: "afoofoo"
        },
        {
            name: "LeaveAloneDisjointInsert",
            input: "abcc",
            ops: function(TokenStreamRewriter r) {
                r.insertBeforeDefault(1, "x");
                r.replaceDefault(2, 3, "foo");
            },
            expected: "axbfoo"
        },
        {
            name: "LeaveAloneDisjointInsert2",
            input: "abcc",
            ops: function(TokenStreamRewriter r) {
                r.replaceDefault(2, 3, "foo");
                r.insertBeforeDefault(1, "x");
            },
            expected: "axbfoo"
        },
        {
            name: "InsertBeforeTokenThenDeleteThatToken",
            input: "abc",
            ops: function(TokenStreamRewriter r) {
                r.insertBeforeDefault(2, "y");
                r.deleteDefaultPos(2);
            },
            expected: "aby"
        },
        {
            name: "DistinguishBetweenInsertAfterAndInsertBeforeToPreserverOrder",
            input: "aa",
            ops: function(TokenStreamRewriter r) {
                r.insertBeforeDefault(0, "<b>");
                r.insertAfterDefault(0, "</b>");
                r.insertBeforeDefault(1, "<b>");
                r.insertAfterDefault(1, "</b>");
            },
            expected: "<b>a</b><b>a</b>"
        },
        {
            name: "DistinguishBetweenInsertAfterAndInsertBeforeToPreserverOrder2",
            input: "aa",
            ops: function(TokenStreamRewriter r) {
                r.insertBeforeDefault(0, "<p>");
                r.insertBeforeDefault(0, "<b>");
                r.insertAfterDefault(0, "</p>");
                r.insertAfterDefault(0, "</b>");
                r.insertBeforeDefault(1, "<b>");
                r.insertAfterDefault(1, "</b>");
            },
            expected: "<b><p>a</p></b><b>a</b>"
        },
        {
            name: "PreservesOrderOfContiguousInserts",
            input: "ab",
            ops: function(TokenStreamRewriter r) {
                r.insertBeforeDefault(0, "<p>");
                r.insertBeforeDefault(0, "<b>");
                r.insertBeforeDefault(0, "<div>");
                r.insertAfterDefault(0, "</p>");
                r.insertAfterDefault(0, "</b>");
                r.insertAfterDefault(0, "</div>");
                r.insertBeforeDefault(1, "!");
            },
            expected: "<div><b><p>a</p></b></div>!b"
        }
    ];
}

@test:Config {}
function tokenStreamRewriterMatchesJavasTests() {
    foreach RewriteCase c in javaRewriteCases() {
        test:assertEquals(rewriteResult(c.input, c.ops), c.expected, c.name);
    }
}

// Java's testReplaceSubsetThenFetch, and getText on intervals and named programs.
@test:Config {}
function tokenStreamRewriterIntervalsAndProgramsMatchJava() {
    TokenStreamRewriter r = rewriterFor("abcccba");
    r.replaceDefault(2, 4, "xyz");
    test:assertEquals(r.getText(DefaultProgramName, newInterval(0, 6)), "abxyzba");
    test:assertEquals(r.getText(DefaultProgramName, newInterval(1, 2)), "bxyz");
    test:assertEquals(r.getText(DefaultProgramName, newInterval(-3, 100)), "abxyzba");
    // a program without instructions returns the stream's text for the interval as given
    test:assertEquals(r.getText("other", newInterval(0, 3)), "abcc");
    r.insertBefore("other", 0, "z");
    test:assertEquals(r.getText("other", newInterval(0, 7)), "zabcccba");
    test:assertTrue(r.getTokenStream() is CommonTokenStream);

    // rollback, deleteProgram, the last rewrite token index
    TokenStreamRewriter r2 = rewriterFor("abc");
    r2.insertBeforeDefault(0, "x");
    r2.insertBeforeDefault(1, "y");
    r2.rollbackDefault(1);
    test:assertEquals(r2.getTextDefault(), "xabc");
    r2.deleteProgramDefault();
    test:assertEquals(r2.getTextDefault(), "abc");
    test:assertEquals(r2.getLastRewriteTokenIndexDefault(), -1);
    r2.setLastRewriteTokenIndex(DefaultProgramName, 5);
    test:assertEquals(r2.getLastRewriteTokenIndexDefault(), 5);
    test:assertEquals(r2.getProgram("new").length(), 0);

    // Java's IllegalArgumentException message
    TokenStreamRewriter r3 = rewriterFor("abc");
    error? e = trap r3.replaceDefault(2, 1, "x");
    test:assertEquals(e is error ? e.message() : "", "replace: range invalid: 2..1(size=4)");
}

// K22 (follow Java): an insert after a token is an InsertBeforeOp in Java, so a later replace
// wipes it or takes its text; Go's reduceToSingleOperationPerIndex missed it and failed with
// "should only be one op per index". A delete has Java's null text, which differs from "".
@test:Config {}
function tokenStreamRewriterFollowsJavaOnK22() {
    test:assertEquals(rewriteResult("abc", function(TokenStreamRewriter r) {
                r.insertAfterDefault(0, "x");
                r.replaceDefault(1, 2, "y");
            }), "axy");
    test:assertEquals(rewriteResult("abc", function(TokenStreamRewriter r) {
                r.insertAfterDefault(1, "x");
                r.replaceDefault(1, 2, "y");
            }), "ay");
    // overlapping deletes combine (Java prints "new rop ..." here, K115; nothing is printed)
    test:assertEquals(rewriteResult("abcccba", function(TokenStreamRewriter r) {
                r.deleteDefault(1, 3);
                r.deleteDefault(2, 5);
            }), "aa");
    // overlapping replaces with "" are not deletes
    test:assertEquals(rewriteResult("abcccba", function(TokenStreamRewriter r) {
                r.replaceDefault(1, 3, "");
                r.replaceDefault(2, 5, "");
            }), "ERROR replace op boundaries of <ReplaceOp@[@2,2:2='c',<99>,1:2]..[@5,5:5='b',<98>,1:5]:\"\"> overlap with previous <ReplaceOp@[@1,1:1='b',<98>,1:1]..[@3,3:3='c',<99>,1:3]:\"\">");
    // Java's StringBuilder.append writes "null" for a null insert text
    test:assertEquals(rewriteResult("abc", r => r.insertBeforeDefault(0, ())), "nullabc");
    test:assertEquals(rewriteResult("abc", function(TokenStreamRewriter r) {
                r.insertBeforeDefault(1, ());
                r.insertBeforeDefault(1, "x");
            }), "axbc");
}

// K114 (Go kept): a delete prints as "DeleteOP", and an insert-after op has an empty name.
// K117 (Go kept): inserts after the last token come out in the map's insertion order (Java's
// HashMap would give "abcqp").
@test:Config {}
function tokenStreamRewriterKeepsGosDisplay() {
    test:assertEquals(rewriteResult("abc", function(TokenStreamRewriter r) {
                r.deleteDefault(0, 2);
                r.insertBeforeDefault(1, "0");
            }), "ERROR insert op <InsertBeforeOp@[@1,1:1='b',<98>,1:1]:\"0\"> within boundaries of previous <DeleteOP@[@0,0:0='a',<97>,1:0]..[@2,2:2='c',<99>,1:2]>");
    test:assertEquals(rewriteResult("abc", function(TokenStreamRewriter r) {
                r.replaceDefault(0, 2, "x");
                r.insertAfterDefault(0, "0");
            }), "ERROR insert op <@[@1,1:1='b',<98>,1:1]:\"0\"> within boundaries of previous <ReplaceOp@[@0,0:0='a',<97>,1:0]..[@2,2:2='c',<99>,1:2]:\"x\">");
    test:assertEquals(rewriteResult("abc", function(TokenStreamRewriter r) {
                r.insertBeforeDefault(6, "p");
                r.insertBeforeDefault(5, "q");
            }), "abcpq");
}
