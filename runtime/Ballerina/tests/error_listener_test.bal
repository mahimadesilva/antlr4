// Tests that the console listener prints Java's "line L:C msg" text on stderr, that the
// proxy listener forwards every call to each delegate in order, that the default
// listener does nothing, and that a proxy without delegates panics with Java's message
// (K82) (PORTING.md D131 to D133). The expected values were printed by Java's
// ConsoleErrorListener, ProxyErrorListener and BaseErrorListener
// (experiments/ref/ErrorListenerCheck.java, 2026-12-03). Java's println and io:fprintln
// end the line with the platform separator (\r\n on Windows), Go's Fprintln with \n; the
// test infrastructure drops \r from a program's output (StreamReader).

import ballerina/io;
import ballerina/test;

class RecordingListener {
    *ErrorListener;
    string name;
    string[] log;

    function init(string name, string[] log) {
        self.name = name;
        self.log = log;
    }

    public function syntaxError(Recognizer recognizer, any offendingSymbol, int line, int column, string msg, RecognitionException? e) {
        self.log.push(self.name + ".syntaxError(" + (offendingSymbol is () ? "null" : sprint(offendingSymbol)) + "," + line.toString() + "," + column.toString()
            + "," + msg + "," + (e is () ? "nil" : "e") + ")");
    }

    public function reportAmbiguity(Parser recognizer, DFA dfa, int startIndex, int stopIndex, boolean exact, BitSet? ambigAlts, ATNConfigSet configs) {
        self.log.push(self.name + ".reportAmbiguity(" + dfa.decision.toString() + "," + startIndex.toString() + ","
            + stopIndex.toString() + "," + exact.toString() + "," + (ambigAlts is () ? "null" : ambigAlts.toString()) + ","
            + configs.configs.length().toString() + ")");
    }

    public function reportAttemptingFullContext(Parser recognizer, DFA dfa, int startIndex, int stopIndex, BitSet? conflictingAlts, ATNConfigSet configs) {
        self.log.push(self.name + ".reportAttemptingFullContext(" + dfa.decision.toString() + "," + startIndex.toString() + ","
            + stopIndex.toString() + "," + (conflictingAlts is () ? "null" : conflictingAlts.toString()) + ","
            + configs.configs.length().toString() + ")");
    }

    public function reportContextSensitivity(Parser recognizer, DFA dfa, int startIndex, int stopIndex, int prediction, ATNConfigSet configs) {
        self.log.push(self.name + ".reportContextSensitivity(" + dfa.decision.toString() + "," + startIndex.toString() + ","
            + stopIndex.toString() + "," + prediction.toString() + "," + configs.configs.length().toString() + ")");
    }
}

// TestRecognizer and TestParser implement Recognizer by delegating to a BaseRecognizer.
// TestParser implements Parser with the few results the listener and exception tests read
// (parser.go, file 43, D204); the other Parser methods are not reached and panic.
// tests/errors_test.bal uses them too.
class TestRecognizer {
    *Recognizer;

    BaseRecognizer base = new;
    ATN? atn = ();

    function init() {
        self.base = newBaseRecognizer();
    }

    public function getLiteralNames() returns string[]? => self.base.getLiteralNames();
    public function getSymbolicNames() returns string[]? => self.base.getSymbolicNames();
    public function getRuleNames() returns string[]? => self.base.getRuleNames();
    public function sempred(RuleContext? _localctx, int ruleIndex, int actionIndex) returns boolean => self.base.sempred(_localctx, ruleIndex, actionIndex);
    public function precpred(RuleContext? localctx, int precedence) returns boolean => self.base.precpred(localctx, precedence);
    public function getState() returns int => self.base.getState();
    public function setState(int v) => self.base.setState(v);
    public function action(RuleContext? _localctx, int ruleIndex, int actionIndex) => self.base.action(_localctx, ruleIndex, actionIndex);
    public function addErrorListener(ErrorListener 'listener) => self.base.addErrorListener('listener);
    public function removeErrorListeners() => self.base.removeErrorListeners();
    public function getATN() returns ATN? => self.atn;
    public function getErrorListenerDispatch() returns ErrorListener => self.base.getErrorListenerDispatch();
    public function hasError() returns boolean => self.base.hasError();
    public function getError() returns RecognitionException? => self.base.getError();
    public function setError(RecognitionException? err) => self.base.setError(err);
}

class TestParser {
    *Parser;

    BaseRecognizer base = new;
    ATN? atn = ();
    IATNSimulator? interpreter = ();
    ParserRuleContext? ctx = ();
    IntStream? input = ();
    Token? currentToken = ();

    function init() {
        self.base = newBaseRecognizer();
    }

    public function getLiteralNames() returns string[]? => self.base.getLiteralNames();
    public function getSymbolicNames() returns string[]? => self.base.getSymbolicNames();
    public function getRuleNames() returns string[]? => self.base.getRuleNames();
    public function sempred(RuleContext? _localctx, int ruleIndex, int actionIndex) returns boolean => self.base.sempred(_localctx, ruleIndex, actionIndex);
    public function precpred(RuleContext? localctx, int precedence) returns boolean => self.base.precpred(localctx, precedence);
    public function getState() returns int => self.base.getState();
    public function setState(int v) => self.base.setState(v);
    public function action(RuleContext? _localctx, int ruleIndex, int actionIndex) => self.base.action(_localctx, ruleIndex, actionIndex);
    public function addErrorListener(ErrorListener 'listener) => self.base.addErrorListener('listener);
    public function removeErrorListeners() => self.base.removeErrorListeners();
    public function getATN() returns ATN? => self.atn;
    public function getErrorListenerDispatch() returns ErrorListener => self.base.getErrorListenerDispatch();
    public function hasError() returns boolean => self.base.hasError();
    public function getError() returns RecognitionException? => self.base.getError();
    public function setError(RecognitionException? err) => self.base.setError(err);

    public function getInterpreter() returns IATNSimulator? => self.interpreter;

    public function getParserRuleContext() returns ParserRuleContext? => self.ctx;

    public function getInputStream() returns IntStream? => self.input;

    public function getCurrentToken() returns Token? => self.currentToken;

    public function getTokenStream() returns TokenStream? => <TokenStream?>self.input;
    public function getTokenFactory() returns TokenFactory {
        panic error("TestParser.getTokenFactory");
    }
    public function setParserRuleContext(ParserRuleContext? v) {
        self.ctx = v;
    }
    public function consume() returns Token {
        panic error("TestParser.consume");
    }
    public function getParseListeners() returns ParseTreeListener[] => [];
    public function getErrorHandler() returns ErrorStrategy {
        panic error("TestParser.getErrorHandler");
    }
    public function setErrorHandler(ErrorStrategy e) {
        panic error("TestParser.setErrorHandler");
    }
    public function getExpectedTokens() returns IntervalSet {
        panic error("TestParser.getExpectedTokens");
    }
    public function notifyErrorListeners(string msg, Token? offendingToken, RecognitionException? err) {
        panic error("TestParser.notifyErrorListeners");
    }
    public function isExpectedToken(int symbol) returns boolean {
        panic error("TestParser.isExpectedToken");
    }
    public function getPrecedence() returns int {
        panic error("TestParser.getPrecedence");
    }
    public function getRuleInvocationStack(ParserRuleContext? c) returns string[] {
        panic error("TestParser.getRuleInvocationStack");
    }
}

// A RecognitionException that only the listeners see.
class TestException {
    *RecognitionException;

    public function getOffendingToken() returns Token? => ();

    public function getMessage() returns string => "test";

    public function getInputStream() returns IntStream? => ();
}

// What io:fprintln received while captureFprintln is on.
string[] consoleLines = [];

// The mock replaces io:fprintln for every test in the package, so it passes calls
// through to the real function except inside consoleListenerPrintsJavaText, and the
// `after` hook restores that even when the test fails.
@test:Mock {moduleName: "ballerina/io", functionName: "fprintln"}
test:MockFunction fprintlnMock = new;

@test:BeforeSuite
function passFprintlnThrough() {
    test:when(fprintlnMock).callOriginal();
}

function captureFprintln(io:FileOutputStream fileOutputStream, io:Printable... values) {
    string[] parts = [fileOutputStream === io:stderr ? "stderr:" : "stdout:"];
    foreach io:Printable v in values {
        parts.push(v is string ? v : "?");
    }
    consoleLines.push(string:'join("", ...parts));
}

@test:Config {after: passFprintlnThrough}
function consoleListenerPrintsJavaText() {
    test:when(fprintlnMock).call("captureFprintln");
    consoleLines = [];
    ConsoleErrorListenerINSTANCE.syntaxError(new TestRecognizer(), (), 3, 14, "token recognition error at: '#'", ());
    // the report methods are the default listener's no-ops
    ConsoleErrorListenerINSTANCE.reportAmbiguity(new TestParser(), newDFA((), 0), 0, 1, true, (), newATNConfigSet(false));
    ConsoleErrorListenerINSTANCE.reportAttemptingFullContext(new TestParser(), newDFA((), 0), 0, 1, (), newATNConfigSet(false));
    ConsoleErrorListenerINSTANCE.reportContextSensitivity(new TestParser(), newDFA((), 0), 0, 1, 1, newATNConfigSet(false));
    test:assertEquals(consoleLines, ["stderr:line 3:14 token recognition error at: '#'"]);
    test:assertTrue(ConsoleErrorListenerINSTANCE === ConsoleErrorListenerINSTANCE);
    test:assertFalse(newConsoleErrorListener() === ConsoleErrorListenerINSTANCE);
}

@test:Config {}
function proxyListenerForwardsInOrder() {
    string[] log = [];
    ErrorListener[] delegates = [new RecordingListener("a", log), newDefaultErrorListener(), new RecordingListener("b", log)];
    ProxyErrorListener proxy = newProxyErrorListener(delegates);
    DFA dfa = newDFA(newStarLoopEntryState(), 4);
    BitSet alts = newBitSet();
    alts.add(1);
    alts.add(3);
    ATNConfigSet configs = newATNConfigSet(false);
    proxy.syntaxError(new TestRecognizer(), "tok", 1, 2, "msg", ());
    proxy.reportAmbiguity(new TestParser(), dfa, 5, 7, false, alts, configs);
    proxy.reportAttemptingFullContext(new TestParser(), dfa, 5, 8, (), configs);
    proxy.reportContextSensitivity(new TestParser(), dfa, 6, 9, 2, configs);
    // the lexer's call: no offending symbol, with an exception
    proxy.syntaxError(new TestRecognizer(), (), 4, 0, "lex", new TestException());
    test:assertEquals(log, [
        "a.syntaxError(tok,1,2,msg,nil)",
        "b.syntaxError(tok,1,2,msg,nil)",
        "a.reportAmbiguity(4,5,7,false,{1, 3},0)",
        "b.reportAmbiguity(4,5,7,false,{1, 3},0)",
        "a.reportAttemptingFullContext(4,5,8,null,0)",
        "b.reportAttemptingFullContext(4,5,8,null,0)",
        "a.reportContextSensitivity(4,6,9,2,0)",
        "b.reportContextSensitivity(4,6,9,2,0)",
        "a.syntaxError(null,4,0,lex,e)",
        "b.syntaxError(null,4,0,lex,e)"
    ]);

    // each listener is an ErrorListener
    ErrorListener l1 = proxy;
    ErrorListener l2 = ConsoleErrorListenerINSTANCE;
    ErrorListener l3 = newDefaultErrorListener();
    any[] ls = [l1, l2, l3];
    foreach any l in ls {
        test:assertTrue(l is ErrorListener);
    }

    ProxyErrorListener empty = newProxyErrorListener([]);
    empty.syntaxError(new TestRecognizer(), (), 1, 1, "x", ());
    // K82: Java's NullPointerException("delegates"); Go panicked with "delegates is not provided"
    test:assertEquals(panicMessage(trap newProxyErrorListener(())), "delegates");
}
