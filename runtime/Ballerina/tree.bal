// Copyright (c) 2012-2022 The ANTLR Project. All rights reserved.
// Use of this file is governed by the BSD 3-clause license that
// can be found in the LICENSE.txt file in the project root.

// The basic notion of a tree has a parent, a payload, and a list of children.
//  It is the most abstract interface for all the trees used by ANTLR.
///

public Interval TreeInvalidInterval = newInterval(-1, -2);

public type Tree object {
    public function getParent() returns Tree?;
    public function setParent(Tree? parent);
    public function getPayload() returns any;
    public function getChild(int i) returns Tree?;
    public function getChildCount() returns int;
    public function getChildren() returns Tree[];
};

public type SyntaxTree object {
    *Tree;
    // Redeclared for cached-BIR callers (E52, PORTING.md section 3.2, D225).
    public function getParent() returns Tree?;
    public function setParent(Tree? parent);
    public function getPayload() returns any;
    public function getChild(int i) returns Tree?;
    public function getChildCount() returns int;
    public function getChildren() returns Tree[];
    public function getSourceInterval() returns Interval;
};

public type ParseTree object {
    *SyntaxTree;
    // Redeclared for cached-BIR callers (E52, PORTING.md section 3.2, D225).
    public function getSourceInterval() returns Interval;
    public function getParent() returns Tree?;
    public function setParent(Tree? parent);
    public function getPayload() returns any;
    public function getChild(int i) returns Tree?;
    public function getChildCount() returns int;
    public function getChildren() returns Tree[];
    public function accept(ParseTreeVisitor Visitor) returns any;
    public function getText() returns string;
    public function toStringTree(string[]? ruleNames, Recognizer? recog) returns string;
};

public type RuleNode object {
    *ParseTree;
    // Redeclared for cached-BIR callers (E52, PORTING.md section 3.2, D225).
    // toStringTree is omitted: redeclaring it breaks subtyping (E56); reach it via ParseTree.
    public function accept(ParseTreeVisitor Visitor) returns any;
    public function getText() returns string;
    public function getSourceInterval() returns Interval;
    public function getParent() returns Tree?;
    public function setParent(Tree? parent);
    public function getPayload() returns any;
    public function getChild(int i) returns Tree?;
    public function getChildCount() returns int;
    public function getChildren() returns Tree[];
    public function getRuleContext() returns RuleContext;
};

public type TerminalNode distinct object {
    *ParseTree;
    // Redeclared for cached-BIR callers (E52, PORTING.md section 3.2, D225).
    // toStringTree is omitted (E56); reach it via ParseTree.
    public function accept(ParseTreeVisitor Visitor) returns any;
    public function getText() returns string;
    public function getSourceInterval() returns Interval;
    public function getParent() returns Tree?;
    public function setParent(Tree? parent);
    public function getPayload() returns any;
    public function getChild(int i) returns Tree?;
    public function getChildCount() returns int;
    public function getChildren() returns Tree[];
    public function getSymbol() returns Token?;
};

public type ErrorNode distinct object {
    *TerminalNode;
    // Redeclared for cached-BIR callers (E52, PORTING.md section 3.2, D225).
    // toStringTree is omitted (E56); reach it via ParseTree.
    public function getSymbol() returns Token?;
    public function accept(ParseTreeVisitor Visitor) returns any;
    public function getText() returns string;
    public function getSourceInterval() returns Interval;
    public function getParent() returns Tree?;
    public function setParent(Tree? parent);
    public function getPayload() returns any;
    public function getChild(int i) returns Tree?;
    public function getChildCount() returns int;
    public function getChildren() returns Tree[];

    // Public per Q2 constraint 4 so classes in other modules can include *antlr:ErrorNode (D226).
    public function errorNode();
};

public type ParseTreeVisitor object {
    public function visit(ParseTree tree) returns any;
    public function visitChildren(RuleNode node) returns any;
    public function visitTerminal(TerminalNode node) returns any;
    public function visitErrorNode(ErrorNode node) returns any;
};

public class BaseParseTreeVisitor {
    *ParseTreeVisitor;
    // var _ ParseTreeVisitor = &BaseParseTreeVisitor{}

    // The most-derived visitor, which visit and visitChildren pass to accept, as
    // Java's `this` would be. When unset, the base visitor itself (K45).
    public ParseTreeVisitor? virt = ();

    public function visit(ParseTree tree) returns any {
        ParseTreeVisitor? virt = self.virt;
        return tree.accept(virt is () ? self : virt);
    }

    // The default implementation initializes the aggregate result to
    // defaultResult(). Before visiting each child, it
    // calls shouldVisitNextChild; if the result
    // is false no more children are visited and the current aggregate
    // result is returned. After visiting a child, the aggregate result is
    // updated by calling aggregateResult with the
    // previous aggregate result and the result of visiting the child.
    //
    // The default implementation is not safe for use in visitors that modify
    // the tree structure. Visitors that modify the tree should override this
    // method to behave properly in respect to the specific algorithm in use.
    public function visitChildren(RuleNode node) returns any {
        any result = self.defaultResult();
        int n = node.getChildCount();
        foreach int i in 0 ..< n {
            if !self.shouldVisitNextChild(node, result) {
                break;
            }

            ParseTree c = <ParseTree>node.getChild(i);
            ParseTreeVisitor? virt = self.virt;
            any childResult = c.accept(virt is () ? self : virt);
            result = self.aggregateResult(result, childResult);
        }

        return result;
    }

    public function visitTerminal(TerminalNode _p1) returns any {
        return self.defaultResult();
    }

    public function visitErrorNode(ErrorNode _p1) returns any {
        return self.defaultResult();
    }

    // Gets the default value returned by visitor methods. This value is
    // returned by the default implementations of
    // visitTerminal, visitErrorNode.
    // The default implementation of visitChildren
    // initializes its aggregate result to this value.
    //
    // The base implementation returns nil.
    public function defaultResult() returns any {
        return ();
    }

    // Aggregates the results of visiting multiple children of a node. After
    // either all children are visited or shouldVisitNextChild returns
    // false, the aggregate value is returned as the result of
    // visitChildren.
    //
    // The default implementation returns nextResult, meaning
    // visitChildren will return the result of the last child visited
    // (or return the initial value if the node has no children).
    public function aggregateResult(any aggregate, any nextResult) returns any {
        return nextResult;
    }

    // This method is called after visiting each child in
    // visitChildren. This method is first called before the first
    // child is visited; at that point currentResult will be the initial
    // value (in the default implementation, the initial value is returned by a
    // call to defaultResult. This method is not called after the last
    // child is visited.
    //
    // The default implementation always returns true, indicating that
    // visitChildren should only return after all children are visited.
    // One reason to override this method is to provide a "short circuit"
    // evaluation option for situations where the result of visiting a single
    // child has the potential to determine the result of the visit operation as
    // a whole.
    public function shouldVisitNextChild(RuleNode node, any currentResult) returns boolean {
        return true;
    }
}

// TODO: Implement this?
//func (this ParseTreeVisitor) Visit(ctx) {
//	if (Utils.isArray(ctx)) {
//		self := this
//		return ctx.map(function(child) { return VisitAtom(self, child)})
//	} else {
//		return VisitAtom(this, ctx)
//	}
//}
//
//func VisitAtom(Visitor, ctx) {
//	if (ctx.parser == nil) { //is terminal
//		return
//	}
//
//	name := ctx.parser.ruleNames[ctx.ruleIndex]
//	funcName := "Visit" + Utils.titleCase(name)
//
//	return Visitor[funcName](ctx)
//}

public type ParseTreeListener object {
    public function visitTerminal(TerminalNode node);
    public function visitErrorNode(ErrorNode node);
    public function enterEveryRule(ParserRuleContext ctx);
    public function exitEveryRule(ParserRuleContext ctx);
};

public class BaseParseTreeListener {
    *ParseTreeListener;
    // var _ ParseTreeListener = &BaseParseTreeListener{}

    public function visitTerminal(TerminalNode _p1) {
    }

    public function visitErrorNode(ErrorNode _p1) {
    }

    public function enterEveryRule(ParserRuleContext _p1) {
    }

    public function exitEveryRule(ParserRuleContext _p1) {
    }
}

public class TerminalNodeImpl {
    *TerminalNode;
    // var _ TerminalNode = &TerminalNodeImpl{}

    RuleContext? parentCtx = ();
    Token? symbol = ();

    public function getChild(int _p1) returns Tree? {
        return ();
    }

    public function getChildren() returns Tree[] {
        return [];
    }

    public function setChildren(Tree[] _p1) {
        panic error("Cannot set children on terminal node");
    }

    public function getSymbol() returns Token? {
        return self.symbol;
    }

    public function getParent() returns Tree? {
        return self.parentCtx;
    }

    public function setParent(Tree? tree) {
        if tree is () {
            self.parentCtx = ();
        } else {
            self.parentCtx = <RuleContext>tree;
        }
    }

    public function getPayload() returns any {
        return self.symbol;
    }

    public function getSourceInterval() returns Interval {
        Token? symbol = self.symbol;
        if symbol is () {
            return TreeInvalidInterval;
        }
        int tokenIndex = symbol.getTokenIndex();
        return newInterval(tokenIndex, tokenIndex);
    }

    public function getChildCount() returns int {
        return 0;
    }

    public function accept(ParseTreeVisitor v) returns any {
        return v.visitTerminal(self);
    }

    public function getText() returns string {
        return (<Token>self.symbol).getText();
    }

    public function toString() returns string {
        if (<Token>self.symbol).getTokenType() == TokenEOF {
            return "<EOF>";
        }

        return (<Token>self.symbol).getText();
    }

    public function toStringTree(string[]? _p1, Recognizer? _p2) returns string {
        return self.toString();
    }
}

public function newTerminalNodeImpl(Token? symbol) returns TerminalNodeImpl {
    TerminalNodeImpl tn = new;

    tn.parentCtx = ();
    tn.symbol = symbol;

    return tn;
}

// Represents a token that was consumed during reSynchronization
// rather than during a valid Match operation. For example,
// we will create this kind of a node during single token insertion
// and deletion as well as during "consume until error recovery set"
// upon no viable alternative exceptions.

public class ErrorNodeImpl {
    *ErrorNode;
    // var _ ErrorNode = &ErrorNodeImpl{}

    TerminalNodeImpl base = new;

    public function getChild(int i) returns Tree? => self.base.getChild(i);
    public function getChildren() returns Tree[] => self.base.getChildren();
    public function setChildren(Tree[] children) => self.base.setChildren(children);
    public function getSymbol() returns Token? => self.base.getSymbol();
    public function getParent() returns Tree? => self.base.getParent();
    public function setParent(Tree? tree) => self.base.setParent(tree);
    public function getPayload() returns any => self.base.getPayload();
    public function getSourceInterval() returns Interval => self.base.getSourceInterval();
    public function getChildCount() returns int => self.base.getChildCount();
    public function getText() returns string => self.base.getText();
    public function toString() returns string => self.base.toString();
    public function toStringTree(string[]? ruleNames, Recognizer? recog) returns string => self.base.toStringTree(ruleNames, recog);

    public function errorNode() {
    }

    public function accept(ParseTreeVisitor v) returns any {
        return v.visitErrorNode(self);
    }
}

public function newErrorNodeImpl(Token? token) returns ErrorNodeImpl {
    ErrorNodeImpl en = new;
    en.base = newTerminalNodeImpl(token);
    return en;
}

public class ParseTreeWalker {
    // Walk performs a walk on the given parse tree starting at the root and going down recursively
    // with depth-first search. On each node, [EnterRule] is called before
    // recursively walking down into child nodes, then [ExitRule] is called after the recursive call to wind up.
    public function walk(ParseTreeListener 'listener, Tree t) {
        if t is ErrorNode {
            'listener.visitErrorNode(t);
        } else if t is TerminalNode {
            'listener.visitTerminal(t);
        } else {
            self.enterRule('listener, <RuleNode>t);
            int i = 0;
            while i < t.getChildCount() {
                Tree? child = t.getChild(i);
                self.walk('listener, <Tree>child);
                i += 1;
            }
            self.exitRule('listener, <RuleNode>t);
        }
    }

    // EnterRule enters a grammar rule by first triggering the generic event [ParseTreeListener].[EnterEveryRule]
    // then by triggering the event specific to the given parse tree node
    public function enterRule(ParseTreeListener 'listener, RuleNode r) {
        ParserRuleContext ctx = <ParserRuleContext>r.getRuleContext();
        'listener.enterEveryRule(ctx);
        ctx.enterRule('listener);
    }

    // ExitRule exits a grammar rule by first triggering the event specific to the given parse tree node
    // then by triggering the generic event [ParseTreeListener].ExitEveryRule
    public function exitRule(ParseTreeListener 'listener, RuleNode r) {
        ParserRuleContext ctx = <ParserRuleContext>r.getRuleContext();
        ctx.exitRule('listener);
        'listener.exitEveryRule(ctx);
    }
}

public function newParseTreeWalker() returns ParseTreeWalker {
    return new;
}

//goland:noinspection GoUnusedGlobalVariable
public ParseTreeWalker ParseTreeWalkerDefault = newParseTreeWalker();

public class IterativeParseTreeWalker {
    ParseTreeWalker base = new;

    public function enterRule(ParseTreeListener 'listener, RuleNode r) => self.base.enterRule('listener, r);
    public function exitRule(ParseTreeListener 'listener, RuleNode r) => self.base.exitRule('listener, r);

    public function walk(ParseTreeListener 'listener, Tree? t) {
        Tree[] stack = [];
        int[] indexStack = [];
        Tree? currentNode = t;
        int currentIndex = 0;

        while currentNode !== () {
            // pre-order visit
            if currentNode is ErrorNode {
                'listener.visitErrorNode(currentNode);
            } else if currentNode is TerminalNode {
                'listener.visitTerminal(currentNode);
            } else {
                self.enterRule('listener, <RuleNode>currentNode);
            }
            // Move down to first child, if exists
            if (<Tree>currentNode).getChildCount() > 0 {
                stack.push(<Tree>currentNode);
                indexStack.push(currentIndex);
                currentIndex = 0;
                currentNode = (<Tree>currentNode).getChild(0);
                continue;
            }

            while true {
                // post-order visit
                if currentNode is RuleNode {
                    self.exitRule('listener, currentNode);
                }
                // No parent, so no siblings
                if stack.length() == 0 {
                    currentNode = ();
                    currentIndex = 0;
                    break;
                }
                // Move to next sibling if possible
                currentIndex += 1;
                if stack[stack.length() - 1].getChildCount() > currentIndex {
                    currentNode = stack[stack.length() - 1].getChild(currentIndex);
                    break;
                }
                // No next, sibling, so move up
                currentNode = stack.pop();
                currentIndex = indexStack.pop();
            }
        }
    }
}

//goland:noinspection GoUnusedExportedFunction
public function newIterativeParseTreeWalker() returns IterativeParseTreeWalker {
    return new;
}
