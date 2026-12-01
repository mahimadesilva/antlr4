// Copyright (c) 2012-2022 The ANTLR Project. All rights reserved.
// Use of this file is governed by the BSD 3-clause license that
// can be found in the LICENSE.txt file in the project root.

public type CharStream object {
    *IntStream;
    public function getText(int 'start, int stop) returns string;
    public function getTextFromTokens(Token? 'start, Token? end) returns string;
    public function getTextFromInterval(Interval i) returns string;
};
