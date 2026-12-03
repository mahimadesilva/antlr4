// Temporary stubs for symbols whose Go file hasn't been ported yet (PORTING.md section 5,
// step 6). Each stub is marked // STUB(<go file>) and is deleted when that file is ported.
// A stub must never be reached by a passing test.

// STUB(prediction_context.go)
// id stands in for the per-object identity that VisitRecord (jcollect.go) keys on
// (PORTING.md section 3.5, map[*X]Y); prediction_context.go decides where it is assigned.
public class PredictionContext {
    int cachedHash = 0;
    int id = 0;

    public function hash() returns int {
        panic error("not ported: prediction_context.go.PredictionContext.Hash");
    }

    public function 'equals(Collectable? other) returns boolean {
        panic error("not ported: prediction_context.go.PredictionContext.Equals");
    }
}

// STUB(comparators.go)
public class ObjEqComparator {
    *Comparator;

    public function equals2(any o1, any o2) returns boolean {
        panic error("not ported: comparators.go.ObjEqComparator.Equals2");
    }

    public function hash1(any o) returns int {
        panic error("not ported: comparators.go.ObjEqComparator.Hash1");
    }
}

// STUB(comparators.go)
ObjEqComparator pContextEqInst = new;

// STUB(comparators.go)
ObjEqComparator semctxEqInst = new;

// STUB(recognizer.go)
// Parameter names from Java's Recognizer; recognizer.go decides them.
public type Recognizer object {
    public function sempred(RuleContext? _localctx, int ruleIndex, int actionIndex) returns boolean;
    public function precpred(RuleContext? localctx, int precedence) returns boolean;
};

// STUB(errors.go)
public type RecognitionException object {
};

// STUB(trees.go)
public function treesStringTree(Tree tree, string[]? ruleNames, Recognizer? recog) returns string {
    panic error("not ported: trees.go.TreesStringTree");
}

// STUB(ll1_analyzer.go)
public class LL1Analyzer {
    public function look(ATNState s, ATNState? stopState, RuleContext? ctx) returns IntervalSet {
        panic error("not ported: ll1_analyzer.go.LL1Analyzer.Look");
    }
}

// STUB(ll1_analyzer.go)
public function newLL1Analyzer(ATN atn) returns LL1Analyzer {
    panic error("not ported: ll1_analyzer.go.NewLL1Analyzer");
}

// STUB(lexer_action.go)
public type LexerAction object {
};
