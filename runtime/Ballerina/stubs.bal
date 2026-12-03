// Temporary stubs for symbols whose Go file hasn't been ported yet (PORTING.md section 5,
// step 6). Each stub is marked // STUB(<go file>) and is deleted when that file is ported.
// A stub must never be reached by a passing test.

// STUB(parser.go)
// getInterpreter returns the object type, not the class ParserATNSimulator (E40).
public type Parser object {
    *Recognizer;

    public function getInterpreter() returns IATNSimulator?;
    public function getParserRuleContext() returns ParserRuleContext?;
    public function getInputStream() returns IntStream?;
    public function getCurrentToken() returns Token?;
};

// STUB(lexer_atn_simulator.go)
// 'match returns the exception instead of panicking (Q3b).
public type ILexerATNSimulator object {
    *IATNSimulator;

    function reset();
    public function 'match(CharStream input, int mode) returns int|RecognitionException;
    public function getCharPositionInLine() returns int;
    public function getLine() returns int;
    public function getText(CharStream input) returns string;
    public function consume(CharStream input);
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
