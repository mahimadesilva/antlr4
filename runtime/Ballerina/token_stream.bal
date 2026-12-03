// Copyright (c) 2012-2022 The ANTLR Project. All rights reserved.
// Use of this file is governed by the BSD 3-clause license that
// can be found in the LICENSE.txt file in the project root.

public type TokenStream object {
    *IntStream;
    // IntStream's methods, declared again so that other modules can call them through this
    // type once the package's compiled BIR is cached (E52, PORTING.md section 3.2).
    public function consume();
    public function LA(int i) returns int;
    public function mark() returns int;
    public function release(int marker);
    public function index() returns int;
    public function seek(int index);
    public function size() returns int;
    public function getSourceName() returns string;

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
