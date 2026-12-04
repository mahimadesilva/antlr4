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


