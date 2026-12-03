// Tests that terminal and error nodes, and the base visitor, behave as Java's do,
// including K45's visitChildren and K46's setParent(()) (PORTING.md D47). The expected
// values were printed by Java's TerminalNodeImpl, ErrorNodeImpl and
// AbstractParseTreeVisitor (experiments/ref/TreeCheck.java, 2026-12-01).

import ballerina/test;

function treeTok(int ttype, string text, int index) returns CommonToken {
    TokenSourceCharStreamPair src = new;
    CommonToken t = newCommonToken(src, ttype, 0, -1, -1);
    t.setText(text);
    t.setTokenIndex(index);
    return t;
}

// A minimal rule node with children, which accepts a visitor as Go's
// BaseParserRuleContext.Accept and Java's RuleContext.accept do. It stands in for
// ParserRuleContext until parser_rule_context.go is ported.
class FakeRuleNode {
    *RuleContext;
    Tree[] children = [];
    Tree? parent = ();

    function add(Tree t) {
        self.children.push(t);
    }

    public function getParent() returns Tree? => self.parent;
    public function setParent(Tree? parent) {
        self.parent = parent;
    }
    public function getPayload() returns any => self;
    public function getChild(int i) returns Tree? => i >= 0 && i < self.children.length() ? self.children[i] : ();
    public function getChildCount() returns int => self.children.length();
    public function getChildren() returns Tree[] => self.children;
    public function getSourceInterval() returns Interval => TreeInvalidInterval;
    public function accept(ParseTreeVisitor Visitor) returns any => Visitor.visitChildren(self);
    public function getText() returns string => "";
    public function toStringTree(string[]? ruleNames, Recognizer? recog) returns string => "";
    public function getRuleContext() returns RuleContext => self;
    public function getInvokingState() returns int => -1;
    public function setInvokingState(int t) {
    }
    public function getRuleIndex() returns int => -1;
    public function isEmpty() returns boolean => true;
    public function getAltNumber() returns int => 0;
    public function setAltNumber(int altNumber) {
    }
    public function toString(string[]? ruleNames, RuleContext? stop) returns string => "";
}

// Java's TextVisitor: overrides visitTerminal and visitErrorNode only, and reaches
// them from the inherited visit and visitChildren through virt.
class TextVisitor {
    *ParseTreeVisitor;
    BaseParseTreeVisitor base = new;

    function init() {
        self.base.virt = self;
    }

    public function visit(ParseTree tree) returns any => self.base.visit(tree);
    public function visitChildren(RuleNode node) returns any => self.base.visitChildren(node);
    public function visitTerminal(TerminalNode node) returns any => "T:" + node.getText();
    public function visitErrorNode(ErrorNode node) returns any => "E:" + node.getText();
}

@test:Config {}
function terminalNodeMatchesJava() {
    TerminalNodeImpl a = newTerminalNodeImpl(treeTok(5, "abc", 4));
    test:assertEquals(a.toString(), "abc");
    test:assertEquals(a.getText(), "abc");
    test:assertEquals(a.toStringTree((), ()), "abc");
    Interval ai = a.getSourceInterval();
    test:assertEquals([ai.'start, ai.stop], [4, 4]);
    test:assertEquals(a.getChildCount(), 0);
    test:assertTrue(a.getChild(0) is ());

    TerminalNodeImpl eof = newTerminalNodeImpl(treeTok(TokenEOF, "x", 9));
    test:assertEquals(eof.toString(), "<EOF>");
    test:assertEquals(eof.getText(), "x");

    Interval ni = newTerminalNodeImpl(()).getSourceInterval();
    test:assertEquals([ni.'start, ni.stop], [-1, -2]);

    FakeRuleNode parent = new;
    a.setParent(parent);
    test:assertTrue(a.getParent() === parent);
    a.setParent(());
    test:assertTrue(a.getParent() is ());
}

@test:Config {}
function errorNodeMatchesJava() {
    ErrorNodeImpl e = newErrorNodeImpl(treeTok(6, "bad", 7));
    TerminalNodeImpl a = newTerminalNodeImpl(treeTok(5, "abc", 4));
    any ea = e;
    any aa = a;
    test:assertTrue(ea is ErrorNode);
    test:assertTrue(ea is TerminalNode);
    test:assertFalse(aa is ErrorNode);
    test:assertEquals(e.toString(), "bad");
    Interval ei = e.getSourceInterval();
    test:assertEquals([ei.'start, ei.stop], [7, 7]);
}

@test:Config {}
function visitorMatchesJava() {
    TextVisitor v = new;
    test:assertEquals(v.visit(newTerminalNodeImpl(treeTok(5, "abc", 4))), "T:abc");
    test:assertEquals(v.visit(newErrorNodeImpl(treeTok(6, "bad", 7))), "E:bad");

    FakeRuleNode ctx = new;
    ctx.add(newTerminalNodeImpl(treeTok(5, "x", 0)));
    ctx.add(newErrorNodeImpl(treeTok(6, "y", 1)));
    test:assertEquals(v.visit(ctx), "E:y");
    test:assertEquals(v.visitChildren(ctx), "E:y");

    FakeRuleNode ctx2 = new;
    ctx2.add(newErrorNodeImpl(treeTok(6, "y", 1)));
    ctx2.add(newTerminalNodeImpl(treeTok(5, "x", 0)));
    test:assertEquals(v.visit(ctx2), "T:x");

    FakeRuleNode empty = new;
    test:assertTrue(v.visit(empty) is ());

    BaseParseTreeVisitor b = new;
    test:assertTrue(b.visit(ctx) is ());
    test:assertTrue(b.visit(newTerminalNodeImpl(treeTok(5, "abc", 4))) is ());
}

// Added after review R-14to21-9.
@test:Config {}
function terminalNodeChildren() {
    TerminalNodeImpl a = newTerminalNodeImpl(treeTok(5, "abc", 4));
    test:assertEquals(a.getChildren().length(), 0);
    error? e = trap a.setChildren([]);
    test:assertTrue(e is error);
    if e is error {
        test:assertEquals(e.message(), "Cannot set children on terminal node");
    }
}
