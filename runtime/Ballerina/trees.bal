// Copyright (c) 2012-2022 The ANTLR Project. All rights reserved.
// Use of this file is governed by the BSD 3-clause license that
// can be found in the LICENSE.txt file in the project root.

// A set of utility routines useful for all kinds of ANTLR trees.

// TreesStringTree prints out a whole tree in LISP form. [getNodeText] is used on the
// node payloads to get the text for the nodes. Detects parse trees and extracts data appropriately.
public function treesStringTree(Tree tree, string[]? ruleNames0, Recognizer? recog) returns string {
    string[]? ruleNames = ruleNames0;

    if recog !is () {
        ruleNames = recog.getRuleNames();
    }

    string s = treesGetNodeText(tree, ruleNames, ());

    s = escapeWhitespace(s, false);
    int c = tree.getChildCount();
    if c == 0 {
        return s;
    }
    string[] res = ["(" + s + " "];
    if c > 0 {
        s = treesStringTree(<Tree>tree.getChild(0), ruleNames, ());
        res.push(s);
    }
    foreach int i in 1 ..< c {
        s = treesStringTree(<Tree>tree.getChild(i), ruleNames, ());
        res.push(" " + s);
    }
    res.push(")");
    return string:'join("", ...res);
}

public function treesGetNodeText(Tree t, string[]? ruleNames0, Parser? recog) returns string {
    string[]? ruleNames = ruleNames0;
    if recog !is () {
        ruleNames = recog.getRuleNames();
    }

    if ruleNames !is () {
        if t is RuleNode {
            RuleContext t3 = t.getRuleContext();
            // K24: Java reads the alternative number from the node itself, so that an
            // override of getAltNumber on it is seen.
            int altNumber = (<RuleContext>t).getAltNumber();

            if altNumber != ATNInvalidAltNumber {
                return ruleNames[t3.getRuleIndex()] + ":" + altNumber.toString();
            }
            return ruleNames[t3.getRuleIndex()];
        } else if t is ErrorNode {
            return sprint(t);
        } else if t is TerminalNode {
            Token? symbol = t.getSymbol();
            if symbol !is () {
                return symbol.getText();
            }
        }
    }

    // no recognition for rule names
    any payload = t.getPayload();
    if payload is Token {
        return payload.getText();
    }

    // K28: Java's toString() of a rule context, which is toString(null, null).
    if payload is RuleContext {
        return payload.toString((), ());
    }
    return sprint(t.getPayload());
}

// TreesGetChildren returns am ordered list of all children of this node
//
//goland:noinspection GoUnusedExportedFunction
public function treesGetChildren(Tree t) returns Tree[] {
    Tree[] list = [];
    foreach int i in 0 ..< t.getChildCount() {
        list.push(<Tree>t.getChild(i));
    }
    return list;
}

// TreesgetAncestors returns a list of all ancestors of this node.  The first node of list is the root
// and the last node is the parent of this node.
//
//goland:noinspection GoUnusedExportedFunction
public function treesgetAncestors(Tree t0) returns Tree[] {
    Tree? t = t0;
    Tree[] ancestors = [];
    t = (<Tree>t).getParent();
    while t !is () {
        Tree[] f = [t];
        ancestors = [...f, ...ancestors];
        t = t.getParent();
    }
    return ancestors;
}

//goland:noinspection GoUnusedExportedFunction
public function treesFindAllTokenNodes(ParseTree t, int ttype) returns ParseTree[] {
    return treesfindAllNodes(t, ttype, true);
}

//goland:noinspection GoUnusedExportedFunction
public function treesfindAllRuleNodes(ParseTree t, int ruleIndex) returns ParseTree[] {
    return treesfindAllNodes(t, ruleIndex, false);
}

public function treesfindAllNodes(ParseTree t, int index, boolean findTokens) returns ParseTree[] {
    ParseTree[] nodes = [];
    treesFindAllNodes(t, index, findTokens, nodes);
    return nodes;
}

function treesFindAllNodes(ParseTree t, int index, boolean findTokens, ParseTree[] nodes) {
    // check this node (the root) first

    boolean ok = t is TerminalNode;
    boolean ok2 = t is ParserRuleContext;

    if findTokens && ok {
        TerminalNode t2 = <TerminalNode>t;
        if (<Token>t2.getSymbol()).getTokenType() == index {
            nodes.push(t2);
        }
    } else if !findTokens && ok2 {
        ParserRuleContext t3 = <ParserRuleContext>t;
        if t3.getRuleIndex() == index {
            nodes.push(t3);
        }
    }
    // check children
    foreach int i in 0 ..< t.getChildCount() {
        treesFindAllNodes(<ParseTree>t.getChild(i), index, findTokens, nodes);
    }
}

//goland:noinspection GoUnusedExportedFunction
public function treesDescendants(ParseTree t) returns ParseTree[] {
    ParseTree[] nodes = [t];
    foreach int i in 0 ..< t.getChildCount() {
        nodes.push(...treesDescendants(<ParseTree>t.getChild(i)));
    }
    return nodes;
}
