// Copyright (c) 2012-2022 The ANTLR Project. All rights reserved.
// Use of this file is governed by the BSD 3-clause license that
// can be found in the LICENSE.txt file in the project root.

// RuleContext is a record of a single rule invocation. It knows
// which context invoked it, if any. If there is no parent context, then
// naturally the invoking state is not valid.  The parent link
// provides a chain upwards from the current rule invocation to the root
// of the invocation tree, forming a stack.
//
// We actually carry no information about the rule associated with this context (except
// when parsing). We keep only the state number of the invoking state from
// the [ATN] submachine that invoked this. Contrast this with the s
// pointer inside [ParserRuleContext] that tracks the current state
// being "executed" for the current rule.
//
// The parent contexts are useful for computing lookahead sets and
// getting error information.
//
// These objects are used during parsing and prediction.
// For the special case of parsers, we use the struct
// [ParserRuleContext], which embeds a RuleContext.
//
// @see ParserRuleContext
public type RuleContext object {
    *RuleNode;
    // Redeclared for cached-BIR callers (E52, PORTING.md section 3.2, D225).
    // getRuleContext and toStringTree are omitted: redeclaring either breaks subtyping
    // (E56); reach them via RuleNode or ParseTree.
    public function accept(ParseTreeVisitor Visitor) returns any;
    public function getText() returns string;
    public function getSourceInterval() returns Interval;
    public function getParent() returns Tree?;
    public function setParent(Tree? parent);
    public function getPayload() returns any;
    public function getChild(int i) returns Tree?;
    public function getChildCount() returns int;
    public function getChildren() returns Tree[];

    public function getInvokingState() returns int;
    public function setInvokingState(int t);

    public function getRuleIndex() returns int;
    public function isEmpty() returns boolean;

    public function getAltNumber() returns int;
    public function setAltNumber(int altNumber);

    public function toString(string[]? ruleNames, RuleContext? stop) returns string;
};
