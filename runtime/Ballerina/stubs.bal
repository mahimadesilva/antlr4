// Temporary stubs for symbols whose Go file hasn't been ported yet (PORTING.md section 5,
// step 6). Each stub is marked // STUB(<go file>) and is deleted when that file is ported.
// A stub must never be reached by a passing test.

// STUB(recognizer.go)
// Parameter names from Java's Recognizer; recognizer.go decides them.
public type Recognizer object {
    public function sempred(RuleContext? _localctx, int ruleIndex, int actionIndex) returns boolean;
    public function precpred(RuleContext? localctx, int precedence) returns boolean;
};

// STUB(errors.go)
public type RecognitionException object {
};

// STUB(parser.go)
public type Parser object {
};

// STUB(trees.go)
public function treesStringTree(Tree tree, string[]? ruleNames, Recognizer? recog) returns string {
    panic error("not ported: trees.go.TreesStringTree");
}

// STUB(lexer_action.go)
public type LexerAction object {
};

// STUB(lexer_action_executor.go)
public class LexerActionExecutor {
    public function hash() returns int {
        panic error("not ported: lexer_action_executor.go.LexerActionExecutor.Hash");
    }

    public function 'equals(any other) returns boolean {
        panic error("not ported: lexer_action_executor.go.LexerActionExecutor.Equals");
    }
}
