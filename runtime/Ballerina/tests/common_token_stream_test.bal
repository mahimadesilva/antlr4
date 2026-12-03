import ballerina/test;

function tokenTexts(Token[]? ts) returns string {
    if ts is () {
        return "null";
    }
    return sprintSlice(ts.map(t => t.getText()));
}

function tokenStream(string text, int channel) returns CommonTokenStream {
    var [lexer, _, _] = fakeLexer(text);
    return newCommonTokenStream(lexer, channel);
}

// Expected values from experiments/ref/CommonTokenStreamCheck.java (Java's CommonTokenStream
// over the same lexer double, where 'h' goes to channel 1).
@test:Config {}
function commonTokenStreamMatchesJava() {
    CommonTokenStream s = tokenStream("ahbhhc", 0);
    test:assertEquals([(<Token>s.LT(1)).getText(), (<Token>s.LT(2)).getText(), (<Token>s.LT(3)).getText(), (<Token>s.LT(4)).getText()],
        ["a", "b", "c", "<EOF>"]);
    test:assertEquals(s.LA(4), TokenEOF);
    test:assertEquals([s.index(), s.size()], [0, 7]);
    s.consume();
    test:assertEquals(s.index(), 2);
    test:assertEquals((<Token>s.LT(1)).getText(), "b");
    test:assertEquals((<Token>s.LT(-1)).getText(), "a");
    s.consume();
    s.consume();
    test:assertEquals([s.index(), s.LA(1)], [6, TokenEOF]);
    test:assertEquals([(<Token>s.LT(-1)).getText(), (<Token>s.LT(-2)).getText(), (<Token>s.LT(-3)).getText()], ["c", "b", "a"]);
    error? e = trap s.consume();
    test:assertEquals((<error>e).message(), "cannot consume EOF");
    s.seek(5);
    test:assertEquals(s.index(), 5);
    test:assertEquals((<Token>s.LT(-2)).getText(), "a");
    // K103: Go's LB has no i > 0 test, so it runs past the first token and returns nil;
    // Java returns the first token
    test:assertTrue(s.LT(-3) is ());

    test:assertEquals(tokenTexts(s.getHiddenTokensToRight(0, -1)), "[h]");
    test:assertEquals(tokenTexts(s.getHiddenTokensToRight(2, 1)), "[h h]");
    test:assertEquals(tokenTexts(s.getHiddenTokensToRight(5, -1)), "null");
    test:assertEquals(tokenTexts(s.getHiddenTokensToLeft(5, -1)), "[h h]");
    test:assertEquals(tokenTexts(s.getHiddenTokensToLeft(2, 0)), "null");
    test:assertEquals(tokenTexts(s.getHiddenTokensToLeft(0, -1)), "null");
    Token[]?|error r = trap s.getHiddenTokensToRight(7, -1);
    test:assertEquals((<error>r).message(), "7 not in 0..6");

    // K21: stop is included, as in Java's get(start, stop)
    test:assertEquals(tokenTexts(s.getTokens(0, 3, ())), "[a h b h]");
    test:assertEquals(tokenTexts(s.getTokens(4, 9, ())), "[h c]");
    IntervalSet b = newIntervalSet();
    b.addOne(98);
    test:assertEquals(tokenTexts(s.getTokens(0, 3, b)), "[b]");

    test:assertEquals(s.getAllText(), "ahbhhc");
    test:assertEquals(s.getTextFromInterval(newInterval(1, 3)), "hbh");
    test:assertEquals(s.getTextFromTokens(s.get(2), s.get(5)), "bhhc");
    test:assertEquals(s.getTextFromTokens((), s.get(5)), "");
    test:assertEquals(s.getTextFromInterval(newInterval(-1, 3)), "");

    // K21: reset only seeks, keeping the buffered tokens
    s.reset();
    test:assertEquals([s.index(), s.size(), s.getNumberOfOnChannelTokens()], [0, 7, 4]);
    s.seek(1);
    test:assertEquals(s.index(), 2);
    test:assertEquals(s.getAllTokens().map(t => t.toString()), [
        "[@0,0:0='a',<97>,1:0]",
        "[@1,1:1='h',<104>,channel=1,1:1]",
        "[@2,2:2='b',<98>,1:2]",
        "[@3,3:3='h',<104>,channel=1,1:3]",
        "[@4,4:4='h',<104>,channel=1,1:4]",
        "[@5,5:5='c',<99>,1:5]",
        "[@6,6:5='<EOF>',<-1>,1:6]"
    ]);

    CommonTokenStream h = tokenStream("hha", 0);
    test:assertEquals(h.index(), -1);
    test:assertEquals((<Token>h.LT(1)).getText(), "a");
    test:assertEquals(h.index(), 2);
    test:assertEquals(tokenTexts(h.getHiddenTokensToLeft(2, -1)), "[h h]");

    CommonTokenStream h1 = tokenStream("ahb", 1);
    test:assertEquals((<Token>h1.LT(1)).getText(), "h");
    test:assertEquals(h1.index(), 1);
    // K102: past the last token on channel 1, Go's nextTokenOnChannel returns -1 where
    // Java's returns the EOF index, so Go's LT(2) indexes tokens[-1] and panics; Java
    // returns EOF
    Token?|error t = trap h1.LT(2);
    test:assertTrue(t is error);
    test:assertEquals(h1.getNumberOfOnChannelTokens(), 1);
}

// Review R-38to40-4: expected values from experiments/ref/CommonTokenStreamEdgeCheck.java
// (Java's CommonTokenStream over the same lexer double).
@test:Config {}
function commonTokenStreamEdgeCasesMatchJava() {
    CommonTokenStream s = tokenStream("ahbhhc", 0);
    test:assertEquals(s.index(), -1);
    // consume on a stream not yet initialized initializes it first
    s.consume();
    test:assertEquals([s.index(), (<Token>s.LT(1)).getText()], [2, "b"]);
    s.fill();
    test:assertEquals([s.size(), s.index()], [7, 2]);
    // to the right of the last token and of EOF
    test:assertEquals(tokenTexts(s.getHiddenTokensToRight(5, -1)), "null");
    test:assertEquals(tokenTexts(s.getHiddenTokensToRight(6, -1)), "null");
    test:assertEquals(tokenTexts(s.getHiddenTokensToRight(6, 1)), "null");

    // K102 on channel 0: past the end of the buffer, Go's nextTokenOnChannel returns -1, so
    // seek leaves the index at -1 and the next LT(1) initializes the stream again and returns
    // the first token; Java's seek(10) gives index 2, and LT(1) is EOF
    CommonTokenStream p = tokenStream("ab", 0);
    p.seek(10);
    test:assertEquals([p.index(), p.size()], [-1, 3]);
    test:assertEquals([(<Token>p.LT(1)).getText(), p.index()], ["a", 0]);
}
