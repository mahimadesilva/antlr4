// Tests that BaseParserRuleContext behaves as Java's ParserRuleContext does, including
// K2, K15, K18, K47, K48 and K50, and that the walkers visit nodes in Java's order
// (PORTING.md D59). The expected values were printed by Java's ParserRuleContext,
// InterpreterRuleContext, ParseTreeWalker and IterativeParseTreeWalker
// (experiments/ref/PrcCheck.java, 2026-12-02).

import ballerina/test;

// Java's InterpreterRuleContext(parent, invokingState, ruleIndex).
function prcCtx(ParserRuleContext? parent, int invokingState, int ruleIndex) returns BaseParserRuleContext {
    BaseParserRuleContext c = newBaseParserRuleContext(parent, invokingState);
    c.ruleIndex = ruleIndex;
    return c;
}

function prcInterval(Interval i) returns int[] => [i.'start, i.stop];

// A context that embeds BaseParserRuleContext, as a generated <Rule>Context does, and
// sets virt (K47).
class DerivedContext {
    *ParserRuleContext;
    BaseParserRuleContext base = new;
    // An alternative number that overrides the embedded context's, when not 0 (K24, D208).
    int altOverride = 0;

    function init() {
        initBaseParserRuleContext(self.base, (), -1);
        self.base.virt = self;
    }

    public function setException(RecognitionException? e) => self.base.setException(e);
    public function addTokenNode(Token? token) returns TerminalNode => self.base.addTokenNode(token);
    public function addErrorNode(Token? badToken) returns ErrorNode => self.base.addErrorNode(badToken);
    public function enterRule(ParseTreeListener 'listener) => self.base.enterRule('listener);
    public function exitRule(ParseTreeListener 'listener) => self.base.exitRule('listener);
    public function setStart(Token? t) => self.base.setStart(t);
    public function getStart() returns Token? => self.base.getStart();
    public function setStop(Token? t) => self.base.setStop(t);
    public function getStop() returns Token? => self.base.getStop();
    public function addChild(RuleContext? child) returns RuleContext => self.base.addChild(child);
    public function removeLastChild() => self.base.removeLastChild();
    public function getInvokingState() returns int => self.base.getInvokingState();
    public function setInvokingState(int t) => self.base.setInvokingState(t);
    public function getRuleIndex() returns int => self.base.getRuleIndex();
    public function isEmpty() returns boolean => self.base.isEmpty();
    public function getAltNumber() returns int => self.altOverride != 0 ? self.altOverride : self.base.getAltNumber();
    public function setAltNumber(int altNumber) => self.base.setAltNumber(altNumber);
    public function toString(string[]? ruleNames, RuleContext? stop) returns string => self.base.toString(ruleNames, stop);
    public function getRuleContext() returns RuleContext => self.base.getRuleContext();
    public function accept(ParseTreeVisitor visitor) returns any => self.base.accept(visitor);
    public function getText() returns string => self.base.getText();
    public function toStringTree(string[]? ruleNames, Recognizer? recog) returns string => self.base.toStringTree(ruleNames, recog);
    public function getSourceInterval() returns Interval => self.base.getSourceInterval();
    public function getParent() returns Tree? => self.base.getParent();
    public function setParent(Tree? parent) => self.base.setParent(parent);
    public function getPayload() returns any => self.base.getPayload();
    public function getChild(int i) returns Tree? => self.base.getChild(i);
    public function getChildCount() returns int => self.base.getChildCount();
    public function getChildren() returns Tree[] => self.base.getChildren();
}

class RecListener {
    *ParseTreeListener;
    string[] events = [];

    public function visitTerminal(TerminalNode node) {
        self.events.push("term " + node.getText());
    }
    public function visitErrorNode(ErrorNode node) {
        self.events.push("err " + node.getText());
    }
    public function enterEveryRule(ParserRuleContext ctx) {
        self.events.push("enter " + ctx.getRuleIndex().toString());
    }
    public function exitEveryRule(ParserRuleContext ctx) {
        self.events.push("exit " + ctx.getRuleIndex().toString());
    }
}

@test:Config {}
function contextToStringMatchesJava() {
    string[] names = ["r0", "r1", "r2"];
    BaseParserRuleContext root = prcCtx((), -1, 0);
    BaseParserRuleContext mid = prcCtx(root, 10, 1);
    _ = root.addChild(mid);
    BaseParserRuleContext leaf = prcCtx(mid, 20, 2);
    _ = mid.addChild(leaf);
    test:assertEquals(leaf.toString((), ()), "[20 10]");
    test:assertEquals(leaf.toString(names, ()), "[r2 r1 r0]");
    test:assertEquals(leaf.toString(names, mid), "[r2 ]");
    test:assertEquals(leaf.toString(names, leaf), "[]");
    test:assertEquals(leaf.toString(["r0"], ()), "[2 1 r0]");
    test:assertEquals(root.toString((), ()), "[]");

    BaseParserRuleContext orphan = newBaseParserRuleContext((), 7);
    test:assertEquals(orphan.getInvokingState(), 7);
    test:assertFalse(orphan.isEmpty());
}

@test:Config {}
function contextChildrenMatchJava() {
    BaseParserRuleContext t = newBaseParserRuleContext((), -1);
    test:assertEquals(t.getText(), "");
    _ = t.addTokenNode(treeTok(5, "a", 0));
    _ = t.addErrorNode(treeTok(6, "b", 1));
    _ = t.addTokenNode(treeTok(5, "c", 2));
    test:assertEquals(t.getText(), "abc");
    test:assertTrue(t.getChild(-1) is ());
    test:assertTrue(t.getChild(3) is ());
    test:assertEquals((<ParseTree>t.getChild(1)).getText(), "b");
    test:assertEquals((<TerminalNode>t.getToken(5, 1)).getText(), "c");
    test:assertTrue(t.getToken(5, 2) is ());
    test:assertEquals((<TerminalNode>t.getToken(6, 0)).getText(), "b");
    test:assertEquals(t.getTokens(5).length(), 2);
    test:assertEquals(t.getTokens(9).length(), 0);
    test:assertEquals(t.getChildCount(), 3);

    BaseParserRuleContext s = newBaseParserRuleContext((), -1);
    test:assertEquals(prcInterval(s.getSourceInterval()), [-1, -2]);
    s.setStart(treeTok(5, "x", 3));
    test:assertEquals(prcInterval(s.getSourceInterval()), [3, 2]);
    s.setStop(treeTok(5, "y", 1));
    test:assertEquals(prcInterval(s.getSourceInterval()), [3, 2]);
    s.setStop(treeTok(5, "y", 5));
    test:assertEquals(prcInterval(s.getSourceInterval()), [3, 5]);

    BaseParserRuleContext r = newBaseParserRuleContext((), -1);
    _ = r.addTokenNode(treeTok(5, "a", 0));
    r.removeLastChild();
    test:assertEquals(r.getChildCount(), 0);
    error? e = trap r.removeLastChild();
    test:assertTrue(e is error);
    BaseParserRuleContext none = newBaseParserRuleContext((), -1);
    none.removeLastChild();
    test:assertEquals(none.getChildCount(), 0);

    BaseParserRuleContext root = prcCtx((), -1, 0);
    BaseParserRuleContext mid = prcCtx(root, 10, 1);
    _ = root.addChild(mid);
    _ = root.addTokenNode(treeTok(5, "c", 2));
    test:assertEquals(root.getTypedRuleContexts(ParserRuleContext).length(), 1);
    test:assertTrue(root.getTypedRuleContext(ParserRuleContext, 0) === mid);
    test:assertTrue(root.getTypedRuleContext(ParserRuleContext, 1) is ());
}

@test:Config {}
function copyFromMatchesJava() {
    BaseParserRuleContext root = prcCtx((), -1, 0);
    BaseParserRuleContext src = newBaseParserRuleContext(root, 33);
    src.setStart(treeTok(5, "s", 4));
    src.setStop(treeTok(5, "e", 8));
    _ = src.addTokenNode(treeTok(5, "a", 0));
    ErrorNode en = src.addErrorNode(treeTok(6, "bad", 1));
    _ = src.addChild(newBaseParserRuleContext(src, 40));
    BaseParserRuleContext dst = newBaseParserRuleContext((), -1);
    dst.copyFrom(src);
    test:assertEquals(dst.getChildCount(), 1);
    test:assertEquals((<ParseTree>dst.getChild(0)).getText(), "bad");
    test:assertTrue(en.getParent() === dst);
    test:assertEquals(dst.getInvokingState(), 33);
    test:assertTrue(dst.getParent() === root);
    test:assertEquals(prcInterval(dst.getSourceInterval()), [4, 8]);

    BaseParserRuleContext dst2 = newBaseParserRuleContext((), -1);
    dst2.copyFrom(newBaseParserRuleContext((), -1));
    test:assertTrue(dst2.children is ());
}

@test:Config {}
function derivedContextIsHandedOut() {
    DerivedContext d = new;
    TerminalNode n = d.addTokenNode(treeTok(5, "a", 0));
    ErrorNode e = d.addErrorNode(treeTok(6, "b", 1));
    test:assertTrue(n.getParent() === d);
    test:assertTrue(e.getParent() === d);
    test:assertTrue(d.getRuleContext() === d);
    test:assertTrue(d.getPayload() === d);
    test:assertEquals(d.toString(["r0"], d), "[]");
}

@test:Config {}
function walkersMatchJava() {
    BaseParserRuleContext root = prcCtx((), -1, 0);
    BaseParserRuleContext mid = prcCtx(root, 10, 1);
    _ = root.addChild(mid);
    BaseParserRuleContext leaf = prcCtx(mid, 20, 2);
    _ = mid.addChild(leaf);
    _ = leaf.addTokenNode(treeTok(5, "a", 0));
    _ = leaf.addErrorNode(treeTok(6, "b", 1));
    _ = root.addTokenNode(treeTok(5, "c", 2));

    string[] expected = ["enter 0", "enter 1", "enter 2", "term a", "err b", "exit 2", "exit 1", "term c", "exit 0"];
    RecListener rec = new;
    ParseTreeWalkerDefault.walk(rec, root);
    test:assertEquals(rec.events, expected);
    RecListener rec2 = new;
    newIterativeParseTreeWalker().walk(rec2, root);
    test:assertEquals(rec2.events, expected);
}

// Added after review R-14to21-9: interpreter contexts (a nil parent is allowed since
// K55), several subtrees for the iterative walker, typed children, copyFrom onto a
// context with children, and a nil child.
@test:Config {}
function interpreterContextsAndDeepWalksMatchJava() {
    BaseInterpreterRuleContext rr = newBaseInterpreterRuleContext((), -1, 0);
    BaseInterpreterRuleContext m1 = newBaseInterpreterRuleContext(rr, 1, 1);
    _ = rr.addChild(m1);
    _ = m1.addTokenNode(treeTok(5, "a", 0));
    BaseInterpreterRuleContext m2 = newBaseInterpreterRuleContext(rr, 2, 2);
    _ = rr.addChild(m2);
    _ = m2.addTokenNode(treeTok(5, "b", 1));
    BaseInterpreterRuleContext m3 = newBaseInterpreterRuleContext(m2, 3, 3);
    _ = m2.addChild(m3);
    _ = m3.addTokenNode(treeTok(5, "c", 2));
    _ = rr.addTokenNode(treeTok(5, "d", 3));

    string[] expected = ["enter 0", "enter 1", "term a", "exit 1", "enter 2", "term b", "enter 3", "term c",
        "exit 3", "exit 2", "term d", "exit 0"];
    RecListener rec = new;
    ParseTreeWalkerDefault.walk(rec, rr);
    test:assertEquals(rec.events, expected);
    RecListener rec2 = new;
    newIterativeParseTreeWalker().walk(rec2, rr);
    test:assertEquals(rec2.events, expected);
    RecListener rec3 = new;
    newIterativeParseTreeWalker().walk(rec3, ());
    test:assertEquals(rec3.events, []);

    test:assertEquals(m3.toString(["r0", "r1", "r2"], ()), "[3 r2 r0]");
    test:assertEquals(m3.getRuleIndex(), 3);
    test:assertTrue(m3.getPayload() === m3);
    test:assertTrue(m3.getRuleContext() === m3);
    test:assertTrue((<ParseTree>m3.getChild(0)).getParent() === m3);
    test:assertTrue(rr.getParent() is ());
    test:assertEquals(rr.getInvokingState(), -1);
}

@test:Config {}
function typedChildrenAndCopyFromMatchJava() {
    BaseParserRuleContext g = newBaseParserRuleContext((), -1);
    _ = g.addTokenNode(treeTok(5, "a", 0));
    BaseInterpreterRuleContext gi = newBaseInterpreterRuleContext(g, 1, 1);
    _ = g.addChild(gi);
    BaseParserRuleContext gp = newBaseParserRuleContext(g, 2);
    _ = g.addChild(gp);
    _ = g.addTokenNode(treeTok(5, "b", 1));
    test:assertTrue(g.getChildOfType(0, ParserRuleContext) === gi);
    test:assertTrue(g.getChildOfType(1, ParserRuleContext) === gp);
    test:assertTrue(g.getChildOfType(2, ParserRuleContext) is ());
    test:assertTrue(g.getChildOfType(0, BaseInterpreterRuleContext) === gi);
    test:assertTrue(g.getChildOfType(1, BaseInterpreterRuleContext) is ());
    test:assertTrue(g.getTypedRuleContext(BaseInterpreterRuleContext, 0) === gi);
    test:assertEquals(g.getTypedRuleContexts(ParserRuleContext).length(), 2);

    BaseParserRuleContext root = newBaseParserRuleContext((), -1);
    BaseParserRuleContext keep = newBaseParserRuleContext((), -1);
    _ = keep.addTokenNode(treeTok(5, "k", 0));
    keep.copyFrom(newBaseParserRuleContext(root, 9));
    test:assertEquals(keep.getChildCount(), 1);
    test:assertEquals(keep.getInvokingState(), 9);

    // K49: Go's panic is kept
    RuleContext|error nilChild = trap keep.addChild(());
    test:assertTrue(nilChild is error);
}
