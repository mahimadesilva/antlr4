// Copyright (c) 2012-2022 The ANTLR Project. All rights reserved.
// Use of this file is governed by the BSD 3-clause license that
// can be found in the LICENSE.txt file in the project root.

import ballerina/lang.value;

public type ParserRuleContext object {
    *RuleContext;
    // The methods of RuleContext and the types it includes, declared again so that other
    // modules can call them through this type once the package's compiled BIR is cached
    // (E52, PORTING.md section 3.2). toString, getRuleContext and toStringTree are not:
    // declaring any of them again breaks the package's subtyping (E56); callers in other
    // modules reach them through RuleContext, RuleNode or ParseTree (D203).
    public function getInvokingState() returns int;
    public function setInvokingState(int t);
    public function getRuleIndex() returns int;
    public function isEmpty() returns boolean;
    public function getAltNumber() returns int;
    public function setAltNumber(int altNumber);
    public function accept(ParseTreeVisitor Visitor) returns any;
    public function getText() returns string;
    public function getSourceInterval() returns Interval;
    public function getParent() returns Tree?;
    public function setParent(Tree? parent);
    public function getPayload() returns any;
    public function getChild(int i) returns Tree?;
    public function getChildCount() returns int;
    public function getChildren() returns Tree[];

    public function setException(RecognitionException? e);

    public function addTokenNode(Token? token) returns TerminalNode;
    public function addErrorNode(Token? badToken) returns ErrorNode;

    public function enterRule(ParseTreeListener 'listener);
    public function exitRule(ParseTreeListener 'listener);

    public function setStart(Token? t);
    public function getStart() returns Token?;

    public function setStop(Token? t);
    public function getStop() returns Token?;

    public function addChild(RuleContext? child) returns RuleContext;
    public function removeLastChild();
};

public class BaseParserRuleContext {
    *ParserRuleContext;

    RuleContext? parentCtx = ();
    int invokingState = 0;
    public int ruleIndex = 0;

    Token? 'start = ();
    Token? stop = ();
    RecognitionException? exception = ();
    Tree[]? children = ();

    // The most-derived context (a generated <Rule>Context that embeds this one), which
    // the methods below hand out where Go hands out prc and Java hands out this. When
    // unset, this context itself (K47).
    public ParserRuleContext? virt = ();

    function virtOrSelf() returns ParserRuleContext {
        ParserRuleContext? virt = self.virt;
        return virt is () ? self : virt;
    }

    public function setException(RecognitionException? e) {
        self.exception = e;
    }

    public function getChildren() returns Tree[] {
        return self.children ?: [];
    }

    public function copyFrom(BaseParserRuleContext ctx) {
        // from RuleContext
        self.parentCtx = ctx.parentCtx;
        self.invokingState = ctx.invokingState;

        self.'start = ctx.'start;
        self.stop = ctx.stop;

        // copy any error nodes to alt label node
        Tree[]? children = ctx.children;
        if children !is () {
            self.children = [];
            // reset parent pointer for any error nodes
            foreach Tree child in children {
                if child is ErrorNode {
                    child.setParent(self.virtOrSelf());
                    _ = self.addTerminalNodeChild(child);
                }
            }
        }
    }

    public function getText() returns string {
        if self.getChildCount() == 0 {
            return "";
        }

        string[] s = [];
        foreach Tree child in self.children ?: [] {
            s.push((<ParseTree>child).getText());
        }

        return string:'join("", ...s);
    }

    // EnterRule is called when any rule is entered.
    public function enterRule(ParseTreeListener _p1) {
    }

    // ExitRule is called when any rule is exited.
    public function exitRule(ParseTreeListener _p1) {
    }

    // * Does not set parent link other add methods do that
    function addTerminalNodeChild(TerminalNode? child) returns TerminalNode {
        if self.children is () {
            self.children = [];
        }
        if child is () {
            panic error("Child may not be null");
        }
        (<Tree[]>self.children).push(child);
        return child;
    }

    public function addChild(RuleContext? child) returns RuleContext {
        if self.children is () {
            self.children = [];
        }
        if child is () {
            panic error("Child may not be null");
        }
        (<Tree[]>self.children).push(child);
        return child;
    }

    // RemoveLastChild is used by [EnterOuterAlt] to toss out a [RuleContext] previously added as
    // we entered a rule. If we have a label, we will need to remove
    // the generic ruleContext object.
    public function removeLastChild() {
        Tree[]? children = self.children;
        if children !is () {
            _ = children.pop();
        }
    }

    public function addTokenNode(Token? token) returns TerminalNode {

        TerminalNodeImpl node = newTerminalNodeImpl(token);
        _ = self.addTerminalNodeChild(node);
        node.parentCtx = self.virtOrSelf();
        return node;

    }

    public function addErrorNode(Token? badToken) returns ErrorNode {
        ErrorNodeImpl node = newErrorNodeImpl(badToken);
        _ = self.addTerminalNodeChild(node);
        node.base.parentCtx = self.virtOrSelf();
        return node;
    }

    public function getChild(int i) returns Tree? {
        Tree[]? children = self.children;
        if children !is () && i >= 0 && i < children.length() {
            return children[i];
        }

        return ();
    }

    public function getChildOfType(int i0, typedesc<RuleContext>? childType) returns RuleContext? {
        int i = i0;
        if childType is () {
            return <RuleContext>self.getChild(i);
        }

        Tree[] children = self.children ?: [];
        foreach int j in 0 ..< children.length() {
            Tree child = children[j];
            if value:ensureType(child, childType) !is error {
                if i == 0 {
                    return <RuleContext>child;
                }

                i -= 1;
            }
        }

        return ();
    }

    public function toStringTree(string[]? ruleNames, Recognizer? recog) returns string {
        return treesStringTree(self.virtOrSelf(), ruleNames, recog);
    }

    public function getRuleContext() returns RuleContext {
        return self.virtOrSelf();
    }

    public function accept(ParseTreeVisitor visitor) returns any {
        return visitor.visitChildren(self.virtOrSelf());
    }

    public function setStart(Token? t) {
        self.'start = t;
    }

    public function getStart() returns Token? {
        return self.'start;
    }

    public function setStop(Token? t) {
        self.stop = t;
    }

    public function getStop() returns Token? {
        return self.stop;
    }

    public function getToken(int ttype, int i0) returns TerminalNode? {
        int i = i0;

        Tree[] children = self.children ?: [];
        foreach int j in 0 ..< children.length() {
            Tree child = children[j];
            if child is TerminalNode {
                TerminalNode c2 = child;
                if (<Token>c2.getSymbol()).getTokenType() == ttype {
                    if i == 0 {
                        return c2;
                    }

                    i -= 1;
                }
            }
        }
        return ();
    }

    public function getTokens(int ttype) returns TerminalNode[] {
        Tree[]? children = self.children;
        if children is () {
            return [];
        }

        TerminalNode[] tokens = [];

        foreach int j in 0 ..< children.length() {
            Tree child = children[j];
            if child is TerminalNode {
                TerminalNode tchild = child;
                if (<Token>tchild.getSymbol()).getTokenType() == ttype {
                    tokens.push(tchild);
                }
            }
        }

        return tokens;
    }

    public function getPayload() returns any {
        return self.virtOrSelf();
    }

    function getTypedChild(typedesc<RuleContext> ctxType, int i) returns RuleContext? {
        Tree[]? children = self.children;
        if children is () || i < 0 || i >= children.length() {
            return ();
        }

        int j = -1; // what element have we found with ctxType?
        foreach Tree o in children {

            if value:ensureType(o, ctxType) !is error {
                j += 1;
                if j == i {
                    return <RuleContext>o;
                }
            }
        }
        return ();
    }

    // Go lacks generics, so it's not possible for us to return the child with the correct type, but we do
    // check for convertibility

    public function getTypedRuleContext(typedesc<RuleContext> ctxType, int i) returns RuleContext? {
        return self.getTypedChild(ctxType, i);
    }

    public function getTypedRuleContexts(typedesc<RuleContext> ctxType) returns RuleContext[] {
        Tree[]? children = self.children;
        if children is () {
            return [];
        }

        RuleContext[] contexts = [];

        foreach Tree child in children {
            if value:ensureType(child, ctxType) !is error {
                contexts.push(<RuleContext>child);
            }
        }
        return contexts;
    }

    public function getChildCount() returns int {
        Tree[]? children = self.children;
        if children is () {
            return 0;
        }

        return children.length();
    }

    public function getSourceInterval() returns Interval {
        Token? 'start = self.'start;
        Token? stop = self.stop;
        if 'start is () {
            return TreeInvalidInterval;
        }
        if stop is () || stop.getTokenIndex() < 'start.getTokenIndex() {
            return newInterval('start.getTokenIndex(), 'start.getTokenIndex() - 1); // empty
        }

        return newInterval('start.getTokenIndex(), stop.getTokenIndex());
    }

    //need to manage circular dependencies, so export now

    // Print out a whole tree, not just a node, in LISP format
    // (root child1 .. childN). Print just a node if b is a leaf.
    //

    public function toString(string[]? ruleNames, RuleContext? stop) returns string {

        ParserRuleContext? p = self.virtOrSelf();
        string[] s = ["["];
        while p !is () && p !== stop {
            if ruleNames is () {
                if !p.isEmpty() {
                    s.push(p.getInvokingState().toString());
                }
            } else {
                int ri = p.getRuleIndex();
                string ruleName;
                if ri >= 0 && ri < ruleNames.length() {
                    ruleName = ruleNames[ri];
                } else {
                    ruleName = ri.toString();
                }
                s.push(ruleName);
            }
            if p.getParent() !is () && (ruleNames !is () || !(<ParserRuleContext>p.getParent()).isEmpty()) {
                s.push(" ");
            }
            Tree? pi = p.getParent();
            if pi !is () {
                p = <ParserRuleContext>pi;
            } else {
                p = ();
            }
        }
        s.push("]");
        return string:'join("", ...s);
    }

    public function setParent(Tree? v) {
        if v is () {
            self.parentCtx = ();
        } else {
            self.parentCtx = <RuleContext>v;
        }
    }

    public function getInvokingState() returns int {
        return self.invokingState;
    }

    public function setInvokingState(int t) {
        self.invokingState = t;
    }

    public function getRuleIndex() returns int {
        return self.ruleIndex;
    }

    public function getAltNumber() returns int {
        return ATNInvalidAltNumber;
    }

    public function setAltNumber(int _p1) {
    }

    // IsEmpty returns true if the context of b is empty.
    //
    // A context is empty if there is no invoking state, meaning nobody calls
    // current context.
    public function isEmpty() returns boolean {
        return self.invokingState == -1;
    }

    // GetParent returns the combined text of all child nodes. This method only considers
    // tokens which have been added to the parse tree.
    //
    // Since tokens on hidden channels (e.g. whitespace or comments) are not
    // added to the parse trees, they will not appear in the output of this
    // method.
    public function getParent() returns Tree? {
        return self.parentCtx;
    }
}

public function newBaseParserRuleContext(ParserRuleContext? parent, int invokingStateNumber) returns BaseParserRuleContext {
    BaseParserRuleContext prc = new;
    initBaseParserRuleContext(prc, parent, invokingStateNumber);
    return prc;
}

public function initBaseParserRuleContext(BaseParserRuleContext prc, ParserRuleContext? parent, int invokingStateNumber) {
    // What context invoked b rule?
    prc.parentCtx = parent;

    // What state invoked the rule associated with b context?
    // The "return address" is the followState of invokingState
    // If parent is nil, b should be -1.
    prc.invokingState = invokingStateNumber;

    prc.ruleIndex = -1;
    // * If we are debugging or building a parse tree for a Visitor,
    // we need to track all of the tokens and rule invocations associated
    // with prc rule's context. This is empty for parsing w/o tree constr.
    // operation because we don't the need to track the details about
    // how we parse prc rule.
    // /
    prc.children = ();
    prc.'start = ();
    prc.stop = ();
    // The exception that forced prc rule to return. If the rule successfully
    // completed, prc is {@code nil}.
    prc.exception = ();
}

public BaseParserRuleContext ParserRuleContextEmpty = newBaseParserRuleContext((), -1);

public type InterpreterRuleContext object {
    *ParserRuleContext;
};

public class BaseInterpreterRuleContext {
    *InterpreterRuleContext;

    BaseParserRuleContext base = new;

    public function setException(RecognitionException? e) => self.base.setException(e);
    public function getChildren() returns Tree[] => self.base.getChildren();
    public function copyFrom(BaseParserRuleContext ctx) => self.base.copyFrom(ctx);
    public function getText() returns string => self.base.getText();
    public function enterRule(ParseTreeListener 'listener) => self.base.enterRule('listener);
    public function exitRule(ParseTreeListener 'listener) => self.base.exitRule('listener);
    function addTerminalNodeChild(TerminalNode? child) returns TerminalNode => self.base.addTerminalNodeChild(child);
    public function addChild(RuleContext? child) returns RuleContext => self.base.addChild(child);
    public function removeLastChild() => self.base.removeLastChild();
    public function addTokenNode(Token? token) returns TerminalNode => self.base.addTokenNode(token);
    public function addErrorNode(Token? badToken) returns ErrorNode => self.base.addErrorNode(badToken);
    public function getChild(int i) returns Tree? => self.base.getChild(i);
    public function getChildOfType(int i, typedesc<RuleContext>? childType) returns RuleContext? => self.base.getChildOfType(i, childType);
    public function toStringTree(string[]? ruleNames, Recognizer? recog) returns string => self.base.toStringTree(ruleNames, recog);
    public function getRuleContext() returns RuleContext => self.base.getRuleContext();
    public function accept(ParseTreeVisitor visitor) returns any => self.base.accept(visitor);
    public function setStart(Token? t) => self.base.setStart(t);
    public function getStart() returns Token? => self.base.getStart();
    public function setStop(Token? t) => self.base.setStop(t);
    public function getStop() returns Token? => self.base.getStop();
    public function getToken(int ttype, int i) returns TerminalNode? => self.base.getToken(ttype, i);
    public function getTokens(int ttype) returns TerminalNode[] => self.base.getTokens(ttype);
    public function getPayload() returns any => self.base.getPayload();
    function getTypedChild(typedesc<RuleContext> ctxType, int i) returns RuleContext? => self.base.getTypedChild(ctxType, i);
    public function getTypedRuleContext(typedesc<RuleContext> ctxType, int i) returns RuleContext? => self.base.getTypedRuleContext(ctxType, i);
    public function getTypedRuleContexts(typedesc<RuleContext> ctxType) returns RuleContext[] => self.base.getTypedRuleContexts(ctxType);
    public function getChildCount() returns int => self.base.getChildCount();
    public function getSourceInterval() returns Interval => self.base.getSourceInterval();
    public function toString(string[]? ruleNames, RuleContext? stop) returns string => self.base.toString(ruleNames, stop);
    public function setParent(Tree? v) => self.base.setParent(v);
    public function getInvokingState() returns int => self.base.getInvokingState();
    public function setInvokingState(int t) => self.base.setInvokingState(t);
    public function getRuleIndex() returns int => self.base.getRuleIndex();
    public function getAltNumber() returns int => self.base.getAltNumber();
    public function setAltNumber(int altNumber) => self.base.setAltNumber(altNumber);
    public function isEmpty() returns boolean => self.base.isEmpty();
    public function getParent() returns Tree? => self.base.getParent();
}

//goland:noinspection GoUnusedExportedFunction
public function newBaseInterpreterRuleContext(ParserRuleContext? parent, int invokingStateNumber, int ruleIndex) returns BaseInterpreterRuleContext {

    BaseInterpreterRuleContext prc = new;

    prc.base = newBaseParserRuleContext(parent, invokingStateNumber);
    prc.base.virt = prc;

    prc.base.ruleIndex = ruleIndex;

    return prc;
}
