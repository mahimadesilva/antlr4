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

// STUB(trees.go)
public function treesStringTree(Tree tree, string[]? ruleNames, Recognizer? recog) returns string {
    panic error("not ported: trees.go.TreesStringTree");
}
