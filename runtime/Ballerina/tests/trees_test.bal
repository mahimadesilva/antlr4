import ballerina/test;

// D208: the tree utilities against Java's Trees. Expected values from
// experiments/ref/TreesCheck.java (local only). The middle context embeds
// BaseParserRuleContext and overrides the alternative number (K24); without rule names a
// rule node prints Java's toString(null, null) (K28).

function treesTok(int tokenType, string text, int index) returns CommonToken {
    TokenSourceCharStreamPair pair = new;
    CommonToken t = newCommonToken(pair, tokenType, 0, -1, -1);
    t.setText(text);
    t.setTokenIndex(index);
    return t;
}

function treesTexts(Tree[] ts, string[]? names) returns string[] => ts.map(t => treesGetNodeText(t, names, ()));

@test:Config {}
function treesMatchJava() {
    string[] names = ["prog", "stat", "expr"];
    BaseParserRuleContext root = prcCtx((), -1, 0);
    _ = root.addTokenNode(treesTok(97, "a", 0));
    DerivedContext mid = new;
    mid.setParent(root);
    mid.setInvokingState(5);
    mid.base.ruleIndex = 2;
    mid.altOverride = 3;
    _ = root.addChild(mid);
    TerminalNode b = mid.addTokenNode(treesTok(98, "b", 1));
    _ = mid.addErrorNode(treesTok(99, "c", 2));
    BaseParserRuleContext leaf = prcCtx(mid, 7, 1);
    _ = mid.addChild(leaf);
    _ = root.addTokenNode(treesTok(100, "x y\n\tz", 3));
    _ = root.addTokenNode(treesTok(TokenEOF, "<EOF>", 4));

    test:assertEquals(treesStringTree(root, names, ()), "(prog a (expr:3 b c stat) x y\\n\\tz <EOF>)");
    test:assertEquals(root.toStringTree(names, ()), "(prog a (expr:3 b c stat) x y\\n\\tz <EOF>)");
    // K28
    test:assertEquals(treesStringTree(root, (), ()), "([] a ([5] b c [7 5]) x y\\n\\tz <EOF>)");
    test:assertEquals(treesStringTree(leaf, (), ()), "[7 5]");
    test:assertEquals(treesGetNodeText(mid, (), ()), "[5]");
    // K24
    test:assertEquals(treesGetNodeText(mid, names, ()), "expr:3");
    test:assertEquals(treesGetNodeText(<Tree>mid.getChild(1), names, ()), "c");
    test:assertEquals(treesGetNodeText(<Tree>root.getChild(2), names, ()), "x y\n\tz");
    test:assertEquals(treesTexts(treesGetChildren(root), names), ["a", "expr:3", "x y\n\tz", "<EOF>"]);
    test:assertEquals(treesTexts(treesgetAncestors(b), names), ["prog", "expr:3"]);
    test:assertEquals(treesTexts(treesgetAncestors(root), names), []);
    test:assertEquals(treesTexts(treesFindAllTokenNodes(root, 98), names), ["b"]);
    test:assertEquals(treesTexts(treesFindAllTokenNodes(root, 99), names), ["c"]);
    test:assertEquals(treesTexts(treesfindAllRuleNodes(root, 1), names), ["stat"]);
    test:assertEquals(treesTexts(treesfindAllRuleNodes(root, 2), names), ["expr:3"]);
    test:assertEquals(treesTexts(treesDescendants(root), names), ["prog", "a", "expr:3", "b", "c", "stat", "x y\n\tz", "<EOF>"]);
}
