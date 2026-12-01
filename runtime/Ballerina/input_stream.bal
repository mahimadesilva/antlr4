// Copyright (c) 2012-2022 The ANTLR Project. All rights reserved.
// Use of this file is governed by the BSD 3-clause license that
// can be found in the LICENSE.txt file in the project root.

public class InputStream {
    *CharStream;

    string name = "";
    int index_ = 0;
    // Go's []rune as code points (PORTING.md section 3.4). Not a string: getCodePoint is
    // linear in the number of non-BMP characters before the index (E37).
    int[] data = [];
    int size_ = 0;

    function reset() {
        self.index_ = 0;
    }

    // Consume moves the input pointer to the next character in the input stream
    public function consume() {
        if self.index_ >= self.size_ {
            // assert is.LA(1) == TokenEOF
            panic error("cannot consume EOF");
        }
        self.index_ += 1;
    }

    // LA returns the character at the given offset from the start of the input stream
    public function LA(int offset0) returns int {
        int offset = offset0;

        if offset == 0 {
            return 0; // nil
        }
        if offset < 0 {
            offset += 1; // e.g., translate LA(-1) to use offset=0
        }
        int pos = self.index_ + offset - 1;

        if pos < 0 || pos >= self.size_ { // invalid
            return TokenEOF;
        }

        return self.data[pos];
    }

    // LT returns the character at the given offset from the start of the input stream
    public function LT(int offset) returns int {
        return self.LA(offset);
    }

    // Index returns the current offset in to the input stream
    public function index() returns int {
        return self.index_;
    }

    // Size returns the total number of characters in the input stream
    public function size() returns int {
        return self.size_;
    }

    // Mark does nothing here as we have entire buffer
    public function mark() returns int {
        return -1;
    }

    // Release does nothing here as we have entire buffer
    public function release(int _p1) {
    }

    // Seek the input point to the provided index offset
    public function seek(int index) {
        if index <= self.index_ {
            self.index_ = index; // just jump don't update stream state (line,...)
            return;
        }
        // seek forward
        self.index_ = intMin(index, self.size_);
    }

    // GetText returns the text from the input stream from the start to the stop index
    public function getText(int 'start, int stop0) returns string {
        int stop = stop0;
        if stop >= self.size_ {
            stop = self.size_ - 1;
        }
        if 'start >= self.size_ {
            return "";
        }

        return stringFromRunes(self.data.slice('start, stop + 1));
    }

    // GetTextFromTokens returns the text from the input stream from the first character of the start token to the last
    // character of the stop token
    public function getTextFromTokens(Token? 'start, Token? stop) returns string {
        if 'start !is () && stop !is () {
            // K26: the tokens' character positions, as the comment above says; Go passed
            // their token indexes.
            return self.getTextFromInterval(newInterval('start.getStart(), stop.getStop()));
        }

        return "";
    }

    public function getTextFromInterval(Interval i) returns string {
        return self.getText(i.'start, i.stop);
    }

    public function getSourceName() returns string {
        // K26: Java's ANTLRInputStream and CodePointCharStream return the stream's name, or
        // IntStream.UNKNOWN_SOURCE_NAME when it has none; Go returned "Obtained from string".
        if self.name == "" {
            return "<unknown>";
        }
        return self.name;
    }

    // String returns the entire input stream as a string
    public function toString() returns string {
        return stringFromRunes(self.data);
    }
}

// NewIoStream is not ported: Q21 (PORTING.md D35).

// NewInputStream creates a new input stream from the given string
public function newInputStream(string data) returns InputStream {

    InputStream 'is = new;
    // K26: no name, so getSourceName() gives Java's "<unknown>"; Go set "<empty>".
    'is.name = "";
    'is.index_ = 0;
    'is.data = data.toCodePointInts(); // This is actually the most efficient way
    'is.size_ = 'is.data.length(); // number of runes, but we could also use len(data), which is efficient too
    return 'is;
}
