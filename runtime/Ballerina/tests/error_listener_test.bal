// Tests that the console listener prints Java's "line L:C msg" text on stderr, that the
// proxy listener forwards every call to each delegate in order, that the default
// listener does nothing, and that a proxy without delegates panics with Java's message
// (K82) (PORTING.md D131 to D133). The expected values were printed by Java's
// ConsoleErrorListener, ProxyErrorListener and BaseErrorListener
// (experiments/ref/ErrorListenerCheck.java, 2026-12-03); Java's println ends the line with
// the platform separator (\r\n on Windows), Go's Fprintln and io:fprintln with \n.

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
        self.log.push(self.name + ".syntaxError(" + sprint(offendingSymbol) + "," + line.toString() + "," + column.toString()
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

class TestRecognizer {
    *Recognizer;

    public function sempred(RuleContext? _localctx, int ruleIndex, int actionIndex) returns boolean => true;

    public function precpred(RuleContext? localctx, int precedence) returns boolean => true;
}

class TestParser {
}

// What io:fprintln received while consoleCapture is on.
string[] consoleLines = [];

@test:Mock {moduleName: "ballerina/io", functionName: "fprintln"}
test:MockFunction fprintlnMock = new;

function captureFprintln(io:FileOutputStream fileOutputStream, io:Printable... values) {
    string[] parts = [fileOutputStream === io:stderr ? "stderr:" : "stdout:"];
    foreach io:Printable v in values {
        parts.push(v is string ? v : "?");
    }
    consoleLines.push(string:'join("", ...parts));
}

@test:Config {}
function consoleListenerPrintsJavaText() {
    test:when(fprintlnMock).call("captureFprintln");
    consoleLines = [];
    ConsoleErrorListenerINSTANCE.syntaxError(new TestRecognizer(), (), 3, 14, "token recognition error at: '#'", ());
    // the report methods are the default listener's no-ops
    ConsoleErrorListenerINSTANCE.reportAmbiguity(new TestParser(), newDFA((), 0), 0, 1, true, (), newATNConfigSet(false));
    ConsoleErrorListenerINSTANCE.reportAttemptingFullContext(new TestParser(), newDFA((), 0), 0, 1, (), newATNConfigSet(false));
    ConsoleErrorListenerINSTANCE.reportContextSensitivity(new TestParser(), newDFA((), 0), 0, 1, 1, newATNConfigSet(false));
    test:when(fprintlnMock).callOriginal();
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
    test:assertEquals(log, [
        "a.syntaxError(tok,1,2,msg,nil)",
        "b.syntaxError(tok,1,2,msg,nil)",
        "a.reportAmbiguity(4,5,7,false,{1, 3},0)",
        "b.reportAmbiguity(4,5,7,false,{1, 3},0)",
        "a.reportAttemptingFullContext(4,5,8,null,0)",
        "b.reportAttemptingFullContext(4,5,8,null,0)",
        "a.reportContextSensitivity(4,6,9,2,0)",
        "b.reportContextSensitivity(4,6,9,2,0)"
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
