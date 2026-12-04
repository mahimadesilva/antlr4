// Temporary stubs for symbols whose Go file hasn't been ported yet (PORTING.md section 5,
// step 6). Each stub is marked // STUB(<go file>) and is deleted when that file is ported.
// A stub must never be reached by a passing test.

// STUB(error_strategy.go)
public type ErrorStrategy object {
    public function reset(Parser recognizer);
    public function recoverInline(Parser recognizer) returns Token?;
    public function inErrorRecoveryMode(Parser recognizer) returns boolean;
    public function reportMatch(Parser recognizer);
};

// STUB(error_strategy.go)
public function newDefaultErrorStrategy() returns ErrorStrategy {
    panic error("not ported: error_strategy.go.NewDefaultErrorStrategy");
}

// STUB(parser_atn_simulator.go)
public class ParserATNSimulator {
    *IATNSimulator;

    BaseATNSimulator base = new;

    public function sharedContextCache() returns PredictionContextCache? {
        panic error("not ported: parser_atn_simulator.go.ParserATNSimulator.sharedContextCache");
    }

    public function ATN() returns ATN? {
        panic error("not ported: parser_atn_simulator.go.ParserATNSimulator.ATN");
    }

    public function decisionToDFA() returns DFA[] {
        panic error("not ported: parser_atn_simulator.go.ParserATNSimulator.decisionToDFA");
    }

    function reset() {
        panic error("not ported: parser_atn_simulator.go.ParserATNSimulator.reset");
    }
}

// STUB(trace_listener.go)
public class TraceListener {
    *ParseTreeListener;

    public function visitErrorNode(ErrorNode _p1) {
        panic error("not ported: trace_listener.go.TraceListener.VisitErrorNode");
    }

    public function enterEveryRule(ParserRuleContext ctx) {
        panic error("not ported: trace_listener.go.TraceListener.EnterEveryRule");
    }

    public function visitTerminal(TerminalNode node) {
        panic error("not ported: trace_listener.go.TraceListener.VisitTerminal");
    }

    public function exitEveryRule(ParserRuleContext ctx) {
        panic error("not ported: trace_listener.go.TraceListener.ExitEveryRule");
    }
}

// STUB(trace_listener.go)
public function newTraceListener(BaseParser parser) returns TraceListener {
    panic error("not ported: trace_listener.go.NewTraceListener");
}

// STUB(trees.go)
public function treesStringTree(Tree tree, string[]? ruleNames, Recognizer? recog) returns string {
    panic error("not ported: trees.go.TreesStringTree");
}
