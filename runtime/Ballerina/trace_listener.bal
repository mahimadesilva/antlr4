// Copyright (c) 2012-2022 The ANTLR Project. All rights reserved.
// Use of this file is governed by the BSD 3-clause license that
// can be found in the LICENSE.txt file in the project root.

import ballerina/io;

public class TraceListener {
    *ParseTreeListener;
    BaseParser? parser = ();

    public function visitErrorNode(ErrorNode _p1) {
    }

    public function enterEveryRule(ParserRuleContext ctx) {
        BaseParser p = <BaseParser>self.parser;
        io:println("enter   " + (<string[]>p.getRuleNames())[ctx.getRuleIndex()] + ", LT(1)=" + (<Token>(<TokenStream>p.input).LT(1)).getText());
    }

    public function visitTerminal(TerminalNode node) {
        BaseParser p = <BaseParser>self.parser;
        io:println("consume " + sprint(node.getSymbol()) + " rule " + (<string[]>p.getRuleNames())[(<ParserRuleContext>p.ctx).getRuleIndex()]);
    }

    public function exitEveryRule(ParserRuleContext ctx) {
        BaseParser p = <BaseParser>self.parser;
        io:println("exit    " + (<string[]>p.getRuleNames())[ctx.getRuleIndex()] + ", LT(1)=" + (<Token>(<TokenStream>p.input).LT(1)).getText());
    }
}

public function newTraceListener(BaseParser parser) returns TraceListener {
    TraceListener tl = new;
    tl.parser = parser;
    return tl;
}
