// Copyright (c) 2012-2022 The ANTLR Project. All rights reserved.
// Use of this file is governed by the BSD 3-clause license that
// can be found in the LICENSE.txt file in the project root.

public type TokenStream object {
    *IntStream;

    public function LT(int k) returns Token?;
    public function reset();

    public function get(int index) returns Token;
    public function getTokenSource() returns TokenSource?;
    public function setTokenSource(TokenSource tokenSource);

    public function getAllText() returns string;
    public function getTextFromInterval(Interval interval) returns string;
    public function getTextFromRuleContext(RuleContext interval) returns string;
    public function getTextFromTokens(Token? 'start, Token? end) returns string;
};
