// Tests that the exceptions of errors.go behave as Java's RecognitionException,
// LexerNoViableAltException, NoViableAltException, InputMismatchException,
// FailedPredicateException and ParseCancellationException do (PORTING.md D141), with the
// decided differences: K14 (NoViableAltException's offending token), K25
// (LexerNoViableAltException's text), K3 (ParseCancellationException's message), K16 (the
// constructor with a state) and K85 ("" for Java's null message). The expected values were
// printed by experiments/ref/ErrorsCheck.java, 2026-12-03, on the same ATN and tokens.

import ballerina/test;

// A TokenStream that the exceptions only store and compare.
class TestTokenStream {
    *TokenStream;

    public function consume() {
    }

    public function LA(int i) returns int => 0;

    public function mark() returns int => -1;

    public function release(int marker) {
    }

    public function index() returns int => 0;

    public function seek(int index) {
    }

    public function size() returns int => 0;

    public function getSourceName() returns string => "";

    public function LT(int k) returns Token? => ();

    public function reset() {
    }

    public function get(int index) returns Token {
        panic error("not used");
    }

    public function getTokenSource() returns TokenSource? => ();

    public function setTokenSource(TokenSource tokenSource) {
    }

    public function getAllText() returns string => "";

    public function getTextFromInterval(Interval interval) returns string => "";

    public function getTextFromRuleContext(RuleContext interval) returns string => "";

    public function getTextFromTokens(Token? 'start, Token? end) returns string => "";
}

// ErrorsCheck.java's ATN: state 0 caches {5, 7}; state 1 has a predicate transition
// (rule 2, predicate 3); state 2 has a precedence predicate transition and caches {9}.
function errorsATN() returns ATN {
    ATN atn = newATN(ATNTypeParser, 10);
    BasicState s0 = newBasicState();
    BasicState s1 = newBasicState();
    BasicState s2 = newBasicState();
    atn.addState(s0);
    atn.addState(s1);
    atn.addState(s2);
    s0.setNextTokenWithinRule(tokenSet(5, 7));
    s1.addTransition(newPredicateTransition(s0, 2, 3, false), -1);
    s2.addTransition(newPrecedencePredicateTransition(s0, 4), -1);
    s2.setNextTokenWithinRule(tokenSet(9));
    return atn;
}

function textToken(int tokenType, string text) returns CommonToken {
    TokenSourceCharStreamPair src = new;
    CommonToken t = newCommonToken(src, tokenType, TokenDefaultChannel, -1, -1);
    t.setText(text);
    return t;
}

function tokenText(Token? t) returns string => t is () ? "nil" : t.getText();

function errorsParser(ATN atn, TokenStream tokens, ParserRuleContext ctx, Token current) returns TestParser {
    BaseATNSimulator sim = new;
    sim.atn = atn;
    TestParser parser = new;
    parser.atn = atn;
    parser.interpreter = sim;
    parser.input = tokens;
    parser.ctx = ctx;
    parser.currentToken = current;
    return parser;
}

@test:Config {}
function baseRecognitionExceptionMatchesJava() {
    ATN atn = errorsATN();
    TestTokenStream tokens = new;
    BaseParserRuleContext ctx = newBaseParserRuleContext((), -1);
    TestParser parser = errorsParser(atn, tokens, ctx, textToken(5, "cur"));

    parser.setState(0);
    BaseRecognitionException base = newBaseRecognitionException("msg", parser, tokens, ctx);
    test:assertEquals(base.getMessage(), "msg");
    test:assertEquals(base.offendingState, 0);
    test:assertEquals(tokenText(base.getOffendingToken()), "nil");
    test:assertTrue(base.getInputStream() === tokens);
    test:assertEquals((<IntervalSet>base.getExpectedTokens()).toString(), "{5, 7}");
    // K84: Go's String() (the message), not Java's class name
    test:assertEquals(base.toString(), "msg");

    BaseRecognitionException noRec = newBaseRecognitionException("", (), (), ());
    test:assertEquals(noRec.offendingState, -1);
    test:assertTrue(noRec.getExpectedTokens() is ());
}

@test:Config {}
function lexerNoViableAltExceptionMatchesJava() {
    InputStream chars = newInputStream("a\tb\u{1F600}");
    BaseLexer lexer = newBaseLexer(chars);
    lexer.setState(4);
    ATNConfigSet configs = newATNConfigSet(true);
    // K25: Java's format, with the symbol escaped
    map<string> expected = {"0": "LexerNoViableAltException('a')", "1": "LexerNoViableAltException('\\t')",
        "3": "LexerNoViableAltException('\u{1F600}')", "4": "LexerNoViableAltException('')",
        "-1": "LexerNoViableAltException('')"};
    foreach int i in [0, 1, 3, 4, -1] {
        test:assertEquals(newLexerNoViableAltException(lexer, chars, i, configs).toString(), expected[i.toString()]);
    }

    LexerNoViableAltException le = newLexerNoViableAltException(lexer, chars, 2, configs);
    test:assertEquals(le.base.offendingState, 4);
    // K85: "" for Java's null
    test:assertEquals(le.getMessage(), "");
    test:assertEquals(tokenText(le.getOffendingToken()), "nil");
    test:assertTrue(le.getInputStream() === chars);
    test:assertEquals(le.startIndex, 2);
    test:assertTrue(le.deadEndConfigs === configs);
    test:assertTrue(le.base.ctx is ());
    test:assertEquals(newLexerNoViableAltException((), chars, 0, ()).base.offendingState, -1);
}

@test:Config {}
function noViableAltExceptionMatchesJava() {
    ATN atn = errorsATN();
    TestTokenStream tokens = new;
    BaseParserRuleContext ctx = newBaseParserRuleContext((), -1);
    BaseParserRuleContext ctx2 = newBaseParserRuleContext(ctx, 1);
    CommonToken cur = textToken(5, "cur");
    TestParser parser = errorsParser(atn, tokens, ctx, cur);
    ATNConfigSet configs = newATNConfigSet(true);

    // Go.stg's NewNoViableAltException(p, nil, nil, nil, nil, nil), Java's NoViableAltException(parser)
    parser.setState(1);
    NoViableAltException nv1 = newNoViableAltException(parser, (), (), (), (), ());
    // K14: Go's GetOffendingToken() returned nil
    test:assertEquals(tokenText(nv1.getOffendingToken()), "cur");
    test:assertEquals(tokenText(nv1.startToken), "cur");
    test:assertTrue(nv1.base.ctx === ctx);
    test:assertTrue(nv1.getInputStream() === tokens);
    test:assertEquals(nv1.base.offendingState, 1);
    test:assertTrue(nv1.deadEndConfigs is ());
    test:assertEquals(nv1.getMessage(), "");

    NoViableAltException nv2 = newNoViableAltException(parser, tokens, textToken(6, "start"), textToken(7, "off"), configs, ctx2);
    test:assertEquals(tokenText(nv2.getOffendingToken()), "off");
    test:assertEquals(tokenText(nv2.startToken), "start");
    test:assertTrue(nv2.base.ctx === ctx2);
    test:assertTrue(nv2.deadEndConfigs === configs);
}

@test:Config {}
function inputMisMatchExceptionMatchesJava() {
    ATN atn = errorsATN();
    TestTokenStream tokens = new;
    BaseParserRuleContext ctx = newBaseParserRuleContext((), -1);
    BaseParserRuleContext ctx2 = newBaseParserRuleContext(ctx, 1);
    TestParser parser = errorsParser(atn, tokens, ctx, textToken(5, "cur"));

    parser.setState(0);
    InputMisMatchException im1 = newInputMisMatchException(parser);
    test:assertEquals(tokenText(im1.getOffendingToken()), "cur");
    test:assertTrue(im1.base.ctx === ctx);
    test:assertEquals(im1.base.offendingState, 0);
    test:assertEquals((<IntervalSet>im1.getExpectedTokens()).toString(), "{5, 7}");
    test:assertEquals(im1.getMessage(), "");

    // K16: Java's InputMismatchException(parser, state, ctx)
    InputMisMatchException im2 = newInputMisMatchExceptionWithState(parser, 2, ctx2);
    test:assertEquals(tokenText(im2.getOffendingToken()), "cur");
    test:assertTrue(im2.base.ctx === ctx2);
    test:assertEquals(im2.base.offendingState, 2);
    test:assertEquals((<IntervalSet>im2.getExpectedTokens()).toString(), "9");
}

@test:Config {}
function failedPredicateExceptionMatchesJava() {
    ATN atn = errorsATN();
    TestTokenStream tokens = new;
    BaseParserRuleContext ctx = newBaseParserRuleContext((), -1);
    TestParser parser = errorsParser(atn, tokens, ctx, textToken(5, "cur"));

    parser.setState(1);
    // Go.stg passes "" where Java.stg passes no message (K85)
    FailedPredicateException fp1 = newFailedPredicateException(parser, "p", "");
    test:assertEquals(fp1.getMessage(), "failed predicate: {p}?");
    test:assertEquals(fp1.ruleIndex, 2);
    test:assertEquals(fp1.predicateIndex, 3);
    test:assertEquals(fp1.predicate, "p");
    test:assertEquals(tokenText(fp1.getOffendingToken()), "cur");
    test:assertTrue(fp1.base.ctx === ctx);
    test:assertEquals(fp1.base.offendingState, 1);
    test:assertEquals(fp1.toString(), "failed predicate: {p}?");

    FailedPredicateException fp2 = newFailedPredicateException(parser, "p", "custom");
    test:assertEquals(fp2.getMessage(), "custom");

    parser.setState(2);
    FailedPredicateException fp3 = newFailedPredicateException(parser, "q", "");
    test:assertEquals(fp3.ruleIndex, 0);
    test:assertEquals(fp3.predicateIndex, 0);
    test:assertEquals(fp3.getMessage(), "failed predicate: {q}?");
}

@test:Config {}
function parseCancellationExceptionFollowsK3() {
    ParseCancellationException pce = newParseCancellationException();
    // K3: Java's null message; Go panicked "implement me"
    test:assertEquals(pce.getMessage(), "");
    // no Java counterpart: Go's panics are kept
    test:assertEquals(panicMessage(trap pce.getOffendingToken()), "implement me");
    test:assertEquals(panicMessage(trap pce.getInputStream()), "implement me");
}

// The exception classes are distinct (D135), so Go's type switch on them
// (error_strategy.go:105) can't confuse classes with the same members.
@test:Config {}
function exceptionClassesAreDistinct() {
    ATN atn = errorsATN();
    TestTokenStream tokens = new;
    BaseParserRuleContext ctx = newBaseParserRuleContext((), -1);
    TestParser parser = errorsParser(atn, tokens, ctx, textToken(5, "cur"));
    parser.setState(1);

    any[] all = [
        newLexerNoViableAltException((), newInputStream("a"), 0, ()),
        newNoViableAltException(parser, (), (), (), (), ()),
        newInputMisMatchException(parser),
        newFailedPredicateException(parser, "p", ""),
        newParseCancellationException()
    ];
    foreach int i in 0 ..< all.length() {
        any e = all[i];
        test:assertTrue(e is RecognitionException);
        test:assertEquals(e is LexerNoViableAltException, i == 0);
        test:assertEquals(e is NoViableAltException, i == 1);
        test:assertEquals(e is InputMisMatchException, i == 2);
        test:assertEquals(e is FailedPredicateException, i == 3);
        test:assertEquals(e is ParseCancellationException, i == 4);
    }
}
