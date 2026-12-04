// Copyright (c) 2012-2022 The ANTLR Project. All rights reserved.
// Use of this file is governed by the BSD 3-clause license that
// can be found in the LICENSE.txt file in the project root.

import ballerina/io;

//  This is an InputStream that is loaded from a file all at once
//  when you construct the object.

public class FileStream {
    *CharStream;

    InputStream base = new;
    string filename = "";

    function reset() => self.base.reset();
    public function consume() => self.base.consume();
    public function LA(int offset) returns int => self.base.LA(offset);
    public function LT(int offset) returns int => self.base.LT(offset);
    public function index() returns int => self.base.index();
    public function size() returns int => self.base.size();
    public function mark() returns int => self.base.mark();
    public function release(int marker) => self.base.release(marker);
    public function seek(int index) => self.base.seek(index);
    public function getText(int 'start, int stop) returns string => self.base.getText('start, stop);
    public function getTextFromTokens(Token? 'start, Token? stop) returns string => self.base.getTextFromTokens('start, stop);
    public function getTextFromInterval(Interval i) returns string => self.base.getTextFromInterval(i);
    public function toString() returns string => self.base.toString();

    public function getSourceName() returns string {
        return self.filename;
    }
}

//goland:noinspection GoUnusedExportedFunction
public function newFileStream(string fileName) returns FileStream|error {

    // K43, K44: io:fileReadBytes replaces Go's os.Open, Stat and ReadRune loop. Valid UTF-8
    // takes the native string:fromBytes fast path (which keeps every line end and matches
    // Java's U+FFFD-free boundary identically); malformed input falls back to decodeUtf8,
    // which matches Java's CharStreams.fromFileName (E36, E53, D181).
    byte[]|io:Error data = io:fileReadBytes(fileName);
    if data is io:Error {
        return data;
    }

    FileStream fs = new;
    fs.base.index_ = 0;
    fs.base.name = fileName;
    fs.filename = fileName;

    // Pre-build the buffer and read runes efficiently
    //
    string|error decoded = string:fromBytes(data);
    fs.base.data = decoded is string ? decoded.toCodePointInts() : decodeUtf8(data);
    fs.base.size_ = fs.base.data.length(); // Size in runes

    // All done.
    //
    return fs;
}
