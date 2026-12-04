import ballerina/test;

// D204: BaseParser against Java's Parser. Expected values from
// experiments/ref/ParserCheck.java (local only), which runs the same steps on a Java Parser
// over a ListTokenSource with the tokens of tests/lexer_test.bal's lexer double. The
// parsers here are built with newBaseParser, but with ParserTestStrategy, a double of the
// error strategy that delegates to a DefaultErrorStrategy what it doesn't record, and with
// a ParserATNSimulator whose ATN is set directly (parser_atn_simulator.go, file 48).

string[] parserLog = [];

// recoverInline conjures a token with index -1, or, with failRecovery, sets an error on the parser
// as Go's DefaultErrorStrategy does when it can't recover (Q3a).
class ParserTestStrategy {
    *ErrorStrategy;

    DefaultErrorStrategy base = new;
    boolean recovering = false;
    boolean failRecovery = false;

    function init() {
        self.base = newDefaultErrorStrategy();
    }

    public function recover(Parser recognizer, RecognitionException e) => self.base.recover(recognizer, e);

    public function sync(Parser recognizer) => self.base.sync(recognizer);

    public function reportError(Parser recognizer, RecognitionException e) => self.base.reportError(recognizer, e);

    public function reset(Parser recognizer) {
        parserLog.push("reset");
    }

    public function recoverInline(Parser recognizer) returns Token? {
        if self.failRecovery {
            recognizer.setError(newBaseRecognitionException("failed", (), (), ()));
            return ();
        }
        TokenSourceCharStreamPair pair = new;
        CommonToken t = newCommonToken(pair, 122, 0, -1, -1);
        t.setText("<missing z>");
        t.setTokenIndex(-1);
        return t;
    }

    public function inErrorRecoveryMode(Parser recognizer) returns boolean => self.recovering;

    public function reportMatch(Parser recognizer) {
        parserLog.push("reportMatch");
    }
}

class ParserTestListener {
    *ParseTreeListener;

    string name;

    function init(string name) {
        self.name = name;
    }

    public function visitTerminal(TerminalNode node) {
        parserLog.push(self.name + ".visitTerminal(" + node.getText() + ")");
    }

    public function visitErrorNode(ErrorNode node) {
        parserLog.push(self.name + ".visitErrorNode(" + node.getText() + ")");
    }

    public function enterEveryRule(ParserRuleContext ctx) {
        parserLog.push(self.name + ".enterEveryRule(" + ctx.getRuleIndex().toString() + ")");
    }

    public function exitEveryRule(ParserRuleContext ctx) {
        parserLog.push(self.name + ".exitEveryRule(" + ctx.getRuleIndex().toString() + ")");
    }
}

function parserTestCtx(ParserRuleContext? parent, int invokingState, int ruleIndex) returns BaseInterpreterRuleContext {
    return newBaseInterpreterRuleContext(parent, invokingState, ruleIndex);
}

function parserTestTokens(string text) returns CommonTokenStream {
    CommonTokenStream s = tokenStream(text, 0);
    s.fill();
    return s;
}

function parserFor(string text, ParserTestStrategy st) returns BaseParser {
    BaseParser p = newBaseParser(());
    p.base.ruleNames = ["prog", "stat", "expr", "list", "other"];
    p.base.grammarFileName = "DParser.g4";
    p.setErrorHandler(st);
    p.setInputStream(parserTestTokens(text));
    ParserATNSimulator interp = new;
    interp.base.atn = newATNDeserializer(()).deserialize(dParserATN);
    p.interpreter = interp;
    return p;
}

function parserTokenText(Token? t) returns string => t is () ? "null" : t.getText();

// S1: building a tree; after a matched EOF the stop token is the EOF token (K17).
@test:Config {}
function parserBuildsTreesAsJava() {
    parserLog = [];
    ParserTestStrategy st = new;
    BaseParser p = parserFor("ab", st);
    test:assertEquals(parserLog, ["reset"]);
    parserLog = [];
    BaseInterpreterRuleContext r = parserTestCtx((), -1, 0);
    p.enterRule(r, 1, 0);
    p.enterOuterAlt(r, 1);
    test:assertEquals(parserTokenText(p.'match(97)), "a");
    BaseInterpreterRuleContext s = parserTestCtx(r, 5, 1);
    p.enterRule(s, 6, 1);
    p.enterOuterAlt(s, 1);
    test:assertEquals(parserTokenText(p.'match(98)), "b");
    test:assertEquals(p.getRuleInvocationStack(()), ["stat", "prog"]);
    test:assertEquals(p.getRuleInvocationStack(r), ["prog"]);
    test:assertTrue(p.getInvokingContext(0) === r);
    // K53: Java's null when no context has the rule; Go's walk panicked at the root
    test:assertTrue(p.getInvokingContext(9) is ());
    p.exitRule();
    test:assertEquals(p.getState(), 5);
    test:assertEquals(parserTokenText(p.'match(TokenEOF)), "<EOF>");
    p.exitRule();
    test:assertTrue(p.getParserRuleContext() is ());
    test:assertEquals([r.getText(), r.getChildCount().toString()], ["ab<EOF>", "3"]);
    test:assertEquals([parserTokenText(r.getStart()), parserTokenText(r.getStop())], ["a", "<EOF>"]);
    test:assertEquals([parserTokenText(s.getStart()), parserTokenText(s.getStop())], ["b", "b"]);
    test:assertEquals(s.getAltNumber(), 0);
    test:assertEquals(parserLog, ["reportMatch", "reportMatch", "reportMatch"]);

    // a new stream clears matchedEOF (K17); the simulator is taken away first, since its
    // reset (an empty method in Go and Java) is a stub until file 48
    p.interpreter = ();
    p.setTokenStream(parserTestTokens("c"));
    BaseInterpreterRuleContext r2 = parserTestCtx((), -1, 0);
    p.enterRule(r2, 1, 0);
    _ = p.'match(99);
    p.exitRule();
    test:assertEquals(parserTokenText(r2.getStop()), "c");
}

// S2: parse listeners, error recovery and error nodes.
@test:Config {}
function parserNotifiesParseListenersAsJava() {
    ParserTestStrategy st = new;
    BaseParser p = parserFor("abc", st);
    parserLog = [];
    ParserTestListener l1 = new ("l1");
    ParserTestListener l2 = new ("l2");
    p.addParseListener(l1);
    p.addParseListener(l2);
    ParseTreeListener[] live = p.getParseListeners();
    BaseInterpreterRuleContext c = parserTestCtx((), -1, 2);
    p.enterRule(c, 1, 2);
    _ = p.'match(97);
    st.recovering = true;
    _ = p.consume();
    st.recovering = false;
    Token? missing = p.'match(120);
    test:assertEquals([parserTokenText(missing), (<Token>missing).getTokenIndex().toString()], ["<missing z>", "-1"]);
    p.exitRule();
    test:assertEquals(parserLog, ["l1.enterEveryRule(2)", "l2.enterEveryRule(2)", "reportMatch", "l1.visitTerminal(a)",
                "l2.visitTerminal(a)", "l1.visitErrorNode(b)", "l2.visitErrorNode(b)", "l2.exitEveryRule(2)", "l1.exitEveryRule(2)"]);
    test:assertEquals([c.getChildCount().toString(), c.getText()], ["3", "ab<missing z>"]);
    test:assertTrue(c.getChild(0) is TerminalNodeImpl && c.getChild(0) !is ErrorNodeImpl);
    test:assertTrue(c.getChild(1) is ErrorNodeImpl && c.getChild(2) is ErrorNodeImpl);
    // the list getParseListeners returned shrinks with the parser's, as Java's does
    p.removeParseListener(l1);
    test:assertEquals([p.getParseListeners().length(), live.length()], [1, 1]);
    p.removeParseListener(new ParserTestListener("x"));
    p.removeParseListener(());
    p.removeParseListener(l2);
    test:assertEquals(p.getParseListeners().length(), 0);
    test:assertTrue(p.parseListeners is ());
    error? e = trap p.addParseListener(());
    test:assertEquals(e is error ? e.message() : "", "listener");
}

// Q3a: when recoverInline sets an error, match returns nil and adds no node; K3: so does
// matchWildcard (Java's recoverInline throws; Go's matchWildcard went on).
@test:Config {}
function parserMatchStopsOnARecoveryError() {
    ParserTestStrategy st = new;
    BaseParser p = parserFor("a", st);
    BaseInterpreterRuleContext c = parserTestCtx((), -1, 0);
    p.enterRule(c, 1, 0);
    st.failRecovery = true;
    test:assertTrue(p.'match(120) is ());
    p.setError(());
    test:assertTrue(p.'match(TokenEOF) is ());
    p.setError(());
    _ = p.consume();
    test:assertTrue(p.matchWildcard() is ());
    test:assertTrue(p.hasError());
    test:assertEquals(c.getChildCount(), 1);
    st.failRecovery = false;
    p.setError(());
    Token? t = p.matchWildcard();
    test:assertEquals(parserTokenText(t), "<missing z>");
    test:assertEquals(c.getChildCount(), 2);
    test:assertTrue(c.getChild(1) is ErrorNodeImpl);
}

// S3: recursion contexts with listeners and no parent (K53: Java's walk ends at nil;
// Go's type assertion panicked), and without listeners into a parent.
@test:Config {}
function parserRecursionContextsAsJava() {
    ParserTestStrategy st = new;
    BaseParser p = parserFor("ab", st);
    parserLog = [];
    ParserTestListener l1 = new ("l1");
    p.addParseListener(l1);
    BaseInterpreterRuleContext a = parserTestCtx((), -1, 2);
    p.enterRecursionRule(a, 37, 2, 5);
    test:assertEquals([p.getPrecedence().toString(), p.precpred((), 4).toString(), p.precpred((), 5).toString()], ["5", "false", "true"]);
    _ = p.'match(97);
    BaseInterpreterRuleContext b = parserTestCtx((), -1, 2);
    p.pushNewRecursionContext(b, 52, 2);
    _ = p.'match(98);
    p.unrollRecursionContexts(());
    test:assertTrue(p.getParserRuleContext() is ());
    test:assertEquals(p.getPrecedence(), 0);
    test:assertTrue(a.getParent() === b);
    test:assertEquals([a.getInvokingState().toString(), parserTokenText(a.getStop())], ["52", "a"]);
    test:assertEquals([b.getChildCount().toString(), parserTokenText(b.getStart()), parserTokenText(b.getStop())], ["2", "a", "b"]);
    test:assertTrue(b.getParent() is ());
    test:assertEquals(parserLog, ["l1.enterEveryRule(2)", "reportMatch", "l1.visitTerminal(a)", "l1.enterEveryRule(2)",
                "reportMatch", "l1.visitTerminal(b)", "l1.exitEveryRule(2)"]);
    p.removeParseListener(l1);

    BaseInterpreterRuleContext top = parserTestCtx((), -1, 0);
    p.enterRule(top, 1, 0);
    BaseInterpreterRuleContext e = parserTestCtx(top, 5, 2);
    p.enterRecursionRule(e, 37, 2, 0);
    p.unrollRecursionContexts(top);
    test:assertTrue(p.getParserRuleContext() === top);
    test:assertEquals(top.getChildCount(), 1);
    test:assertTrue(top.getChild(0) === e && e.getParent() === top);
}

// S4: expected tokens on the ATN of experiments/ref/atn/DParser.g4.
@test:Config {}
function parserExpectedTokensAsJava() {
    BaseParser p = parserFor("x", new);
    BaseInterpreterRuleContext prog = parserTestCtx((), -1, 0);
    BaseInterpreterRuleContext stat = parserTestCtx(prog, 10, 1);
    p.setParserRuleContext(stat);
    p.setState(19);
    test:assertEquals(p.getExpectedTokens().toString(), "{<EOF>, 1, 3, 9, 11, 13, 15..16}");
    test:assertEquals(p.getExpectedTokensWithinCurrentRule().toString(), "-2");
    test:assertEquals([1, 2, 3, 15, 16, TokenEOF, 4].map(t => p.isExpectedToken(t)), [true, false, true, true, true, true, false]);
    p.setState(17);
    test:assertEquals(p.getExpectedTokens().toString(), "{9, 11, 13, 15..16}");
    test:assertEquals([p.isExpectedToken(15), p.isExpectedToken(1)], [true, false]);
    // K53: a context with an invoking state and no parent
    p.setParserRuleContext(parserTestCtx((), 10, 1));
    p.setState(19);
    test:assertEquals([p.isExpectedToken(2), p.isExpectedToken(TokenEOF), p.isExpectedToken(15)], [false, true, true]);
    p.setParserRuleContext(prog);
    p.setState(15);
    test:assertEquals([p.isExpectedToken(TokenEOF), p.isExpectedToken(1)], [true, false]);
    test:assertEquals(p.getExpectedTokens().toString(), "<EOF>");
}

// S5: notifying the error listeners; the token factory; the source name.
@test:Config {}
function parserNotifiesErrorListenersAsJava() {
    BaseParser p = parserFor("ab", new);
    p.removeErrorListeners();
    string[] log = [];
    p.addErrorListener(new RecordingListener("l", log));
    p.notifyErrorListeners("first", (), ());
    p.setParserRuleContext(parserTestCtx((), -1, 0));
    _ = p.consume();
    p.notifyErrorListeners("second", (<TokenStream>p.getTokenStream()).get(0), ());
    test:assertEquals(log, ["l.syntaxError([@0,0:0='a',<97>,1:0],1,0,first,nil)", "l.syntaxError([@0,0:0='a',<97>,1:0],1,0,second,nil)"]);
    test:assertEquals(p._SyntaxErrors, 2);
    test:assertTrue(p.getTokenFactory() === CommonTokenFactoryDEFAULT);
    // K120 (Go kept): the grammar file name; Java returns the input's source name
    test:assertEquals(p.getSourceName(), "DParser.g4");
    test:assertTrue(p.getInterpreter() is ParserATNSimulator);
    test:assertTrue(p.getATN() is ATN);
    test:assertTrue(p.getInputStream() === p.getTokenStream());
}
