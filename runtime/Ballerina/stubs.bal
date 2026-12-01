// Temporary stubs for symbols whose Go file hasn't been ported yet (PORTING.md section 5,
// step 6). Each stub is marked // STUB(<go file>) and is deleted when that file is ported.
// A stub must never be reached by a passing test.

// STUB(prediction_context.go)
// The real Equals takes a Collectable (jcollect.go); this stub narrows it to what utils.bal passes.
public class PredictionContext {
    public function 'equals(PredictionContext? other) returns boolean {
        panic error("not ported: prediction_context.go.PredictionContext.Equals");
    }
}

// STUB(tree.go)
public type TerminalNode object {
};

// STUB(rule_context.go)
public type RuleContext object {
};
