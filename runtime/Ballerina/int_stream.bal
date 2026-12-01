// Copyright (c) 2012-2022 The ANTLR Project. All rights reserved.
// Use of this file is governed by the BSD 3-clause license that
// can be found in the LICENSE.txt file in the project root.

public type IntStream object {
    public function consume();
    public function LA(int i) returns int;
    public function mark() returns int;
    public function release(int marker);
    public function index() returns int;
    public function seek(int index);
    public function size() returns int;
    public function getSourceName() returns string;
};
