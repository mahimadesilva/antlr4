// Copyright (c) 2012-2022 The ANTLR Project. All rights reserved.
// Use of this file is governed by the BSD 3-clause license that
// can be found in the LICENSE.txt file in the project root.

public type TokenSource object {
    public function nextToken() returns Token;
    public function skip();
    public function more();
    public function getLine() returns int;
    public function getCharPositionInLine() returns int;
    public function getInputStream() returns CharStream?;
    public function getSourceName() returns string;
    public function setTokenFactory(TokenFactory factory);
    public function getTokenFactory() returns TokenFactory;
};
