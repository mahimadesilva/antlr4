// Tests that CommonToken prints as Java's does, including K41's empty-vs-unset text
// (PORTING.md D33). The expected values were printed by Java's CommonToken over
// CharStreams.fromString("ab\tc\n") (experiments/ref/TokCheck.java, 2026-12-01).

import ballerina/test;

// A minimal CharStream over a string, with closed intervals as Go's InputStream uses them.
class FakeCharStream {
    *CharStream;
    string data;

    function init(string data) {
        self.data = data;
    }

    public function consume() {
    }
    public function LA(int i) returns int => 0;
    public function mark() returns int => -1;
    public function release(int marker) {
    }
    public function index() returns int => 0;
    public function seek(int index) {
    }
    public function size() returns int => self.data.length();
    public function getSourceName() returns string => "fake";
    public function getText(int 'start, int stop) returns string => self.data.substring('start, stop + 1);
    public function getTextFromTokens(Token? 'start, Token? end) returns string => "";
    public function getTextFromInterval(Interval i) returns string => self.data.substring(i.'start, i.stop + 1);
}

function fakeSource(CharStream? cs) returns TokenSourceCharStreamPair {
    TokenSourceCharStreamPair p = new;
    p.charStream = cs;
    return p;
}

@test:Config {}
function commonTokenMatchesJava() {
    TokenSourceCharStreamPair src = fakeSource(new FakeCharStream("ab\tc\n"));
    test:assertEquals(newCommonToken(src, 5, 0, 0, 3).toString(), "[@-1,0:3='ab\\tc',<5>,0:-1]");
    test:assertEquals(newCommonToken(src, 4, 0, 3, 4).toString(), "[@-1,3:4='c\\n',<4>,0:-1]");
    test:assertEquals(newCommonToken(src, -1, 0, 5, 4).toString(), "[@-1,5:4='<EOF>',<-1>,0:-1]");
    test:assertEquals(newCommonToken(src, 3, 1, 1, 1).toString(), "[@-1,1:1='b',<3>,channel=1,0:-1]");
    test:assertEquals(newCommonToken(fakeSource(()), 2, 0, 0, 0).toString(), "[@-1,0:0='<no text>',<2>,0:-1]");

    CommonToken s = newCommonToken(src, 5, 0, 0, 3);
    s.setText("");
    test:assertEquals(s.toString(), "[@-1,0:3='',<5>,0:-1]");
    test:assertEquals(s.getText(), "");
    test:assertEquals(s.clone().toString(), "[@-1,0:3='',<5>,0:-1]");

    CommonToken x = newCommonToken(src, 5, 0, 0, 1);
    x.setTokenIndex(7);
    test:assertEquals(x.clone().toString(), "[@7,0:1='ab',<5>,0:-1]");
}

// A TokenSource that reports a fixed position, for the line and column a new token takes.
class FakeTokenSource {
    *TokenSource;
    CharStream input;

    function init(CharStream input) {
        self.input = input;
    }

    public function nextToken() returns Token => newCommonToken(fakeSource(()), 0, 0, 0, 0);
    public function skip() {
    }
    public function more() {
    }
    public function getLine() returns int => 3;
    public function getCharPositionInLine() returns int => 7;
    public function getInputStream() returns CharStream? => self.input;
    public function getSourceName() returns string => "fake";
    public function setTokenFactory(TokenFactory factory) {
    }
    public function getTokenFactory() returns TokenFactory => CommonTokenFactoryDEFAULT;
}

// Cases added after review R-2to11-10 (experiments/ref/TokCheck.java).
@test:Config {}
function commonTokenEdgeCasesMatchJava() {
    test:assertEquals(newCommonToken(fakeSource(new FakeCharStream("a\rb")), 1, 0, 0, 2).toString(), "[@-1,0:2='a\\rb',<1>,0:-1]");

    FakeCharStream cs = new ("ab\tc\n");
    TokenSourceCharStreamPair withSource = new;
    withSource.tokenSource = new FakeTokenSource(cs);
    withSource.charStream = cs;
    test:assertEquals(newCommonToken(withSource, 1, 0, 0, 0).toString(), "[@-1,0:0='a',<1>,3:7]");

    test:assertEquals(newCommonToken(fakeSource(()), 2, 0, 0, 0).clone().toString(), "[@-1,0:0='<no text>',<2>,0:-1]");

    TokenSourceCharStreamPair src = fakeSource(cs);
    Token t = CommonTokenFactoryDEFAULT.create(src, 5, (), 0, 0, 1, 1, 0);
    test:assertEquals(t.toString(), "[@-1,0:1='ab',<5>,1:0]");
    test:assertTrue((<CommonToken>t).base.text is ());
    test:assertEquals(CommonTokenFactoryDEFAULT.create(src, 5, "", 0, 0, 1, 1, 0).toString(), "[@-1,0:1='',<5>,1:0]");
    test:assertEquals(CommonTokenFactoryDEFAULT.create(src, 5, "x", 0, 0, 1, 1, 0).toString(), "[@-1,0:1='x',<5>,1:0]");
    t = newCommonTokenFactory(true).create(src, 5, (), 0, 0, 1, 1, 0);
    test:assertEquals(t.toString(), "[@-1,0:1='ab',<5>,1:0]");
    test:assertEquals((<CommonToken>t).base.text, "ab");
}
