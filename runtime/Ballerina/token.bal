// Copyright (c) 2012-2022 The ANTLR Project. All rights reserved.
// Use of this file is governed by the BSD 3-clause license that
// can be found in the LICENSE.txt file in the project root.

public class TokenSourceCharStreamPair {
    TokenSource? tokenSource = ();
    CharStream? charStream = ();
}

// A token has properties: text, type, line, character position in the line
// (so we can ignore tabs), token channel, index, and source from which
// we obtained this token.

public type Token object {
    public function getSource() returns TokenSourceCharStreamPair?;
    public function getTokenType() returns int;
    public function getChannel() returns int;
    public function getStart() returns int;
    public function getStop() returns int;
    public function getLine() returns int;
    public function getColumn() returns int;

    public function getText() returns string;
    public function setText(string s);

    public function getTokenIndex() returns int;
    public function setTokenIndex(int v);

    public function getTokenSource() returns TokenSource?;
    public function getInputStream() returns CharStream?;

    public function toString() returns string;
};

public class BaseToken {
    *Token;

    TokenSourceCharStreamPair? 'source = ();
    int tokenType = 0; // token type of the token
    int channel = 0; // The parser ignores everything not on DEFAULT_CHANNEL
    int 'start = 0; // optional return -1 if not implemented.
    int stop = 0; // optional return -1 if not implemented.
    int tokenIndex = 0; // from 0..n-1 of the token object in the input stream
    int line = 0; // line=1..n of the 1st character
    int column = 0; // beginning of the line at which it occurs, 0..n-1
    string? text = (); // text of the token. K41: () is Java's null, "" is an empty text.
    boolean readOnly = false;

    public function getChannel() returns int {
        return self.channel;
    }

    public function getStart() returns int {
        return self.'start;
    }

    public function getStop() returns int {
        return self.stop;
    }

    public function getLine() returns int {
        return self.line;
    }

    public function getColumn() returns int {
        return self.column;
    }

    public function getTokenType() returns int {
        return self.tokenType;
    }

    public function getSource() returns TokenSourceCharStreamPair? {
        return self.'source;
    }

    public function getText() returns string {
        // K41: Java returns any text that is set, even "".
        string? text = self.text;
        if text !is () {
            return text;
        }
        CharStream? input = self.getInputStream();
        if input is () {
            return "";
        }
        int n = input.size();
        if self.getStart() < n && self.getStop() < n {
            return input.getTextFromInterval(newInterval(self.getStart(), self.getStop()));
        }
        return "<EOF>";
    }

    public function setText(string text) {
        self.text = text;
    }

    public function getTokenIndex() returns int {
        return self.tokenIndex;
    }

    public function setTokenIndex(int v) {
        self.tokenIndex = v;
    }

    public function getTokenSource() returns TokenSource? {
        return (<TokenSourceCharStreamPair>self.'source).tokenSource;
    }

    public function getInputStream() returns CharStream? {
        return (<TokenSourceCharStreamPair>self.'source).charStream;
    }

    public function toString() returns string {
        string txt = self.getText();
        // K41: Java's getText() is null, and prints as <no text>, only when no text is set
        // and there is no input stream; an empty text prints as ''.
        if !(self.text is () && self.getInputStream() is ()) {
            txt = replaceAll(txt, "\n", "\\n");
            txt = replaceAll(txt, "\r", "\\r");
            txt = replaceAll(txt, "\t", "\\t");
        } else {
            txt = "<no text>";
        }

        string ch;
        if self.getChannel() > 0 {
            ch = ",channel=" + self.getChannel().toString();
        } else {
            ch = "";
        }

        return "[@" + self.getTokenIndex().toString() + "," + self.getStart().toString() + ":" + self.getStop().toString() + "='" +
            txt + "',<" + self.getTokenType().toString() + ">" +
            ch + "," + self.getLine().toString() + ":" + self.getColumn().toString() + "]";
    }
}

public const int TokenInvalidType = 0;

// TokenEpsilon  - during lookahead operations, this "token" signifies we hit the rule end [ATN] state
// and did not follow it despite needing to.
public const int TokenEpsilon = -2;

public const int TokenMinUserTokenType = 1;

public const int TokenEOF = -1;

// TokenDefaultChannel is the default channel upon which tokens are sent to the parser.
//
// All tokens go to the parser (unless [Skip] is called in the lexer rule)
// on a particular "channel". The parser tunes to a particular channel
// so that whitespace etc... can go to the parser on a "hidden" channel.
public const int TokenDefaultChannel = 0;

// TokenHiddenChannel defines the normal hidden channel - the parser wil not see tokens that are not on [TokenDefaultChannel].
//
// Anything on a different channel than TokenDefaultChannel is not parsed by parser.
public const int TokenHiddenChannel = 1;

public class CommonToken {
    *Token;

    BaseToken base = new;

    public function getSource() returns TokenSourceCharStreamPair? => self.base.getSource();
    public function getTokenType() returns int => self.base.getTokenType();
    public function getChannel() returns int => self.base.getChannel();
    public function getStart() returns int => self.base.getStart();
    public function getStop() returns int => self.base.getStop();
    public function getLine() returns int => self.base.getLine();
    public function getColumn() returns int => self.base.getColumn();
    public function getText() returns string => self.base.getText();
    public function setText(string text) => self.base.setText(text);
    public function getTokenIndex() returns int => self.base.getTokenIndex();
    public function setTokenIndex(int v) => self.base.setTokenIndex(v);
    public function getTokenSource() returns TokenSource? => self.base.getTokenSource();
    public function getInputStream() returns CharStream? => self.base.getInputStream();
    public function toString() returns string => self.base.toString();

    // An empty {@link Pair} which is used as the default value of
    // {@link //source} for tokens that do not have a source.

    //CommonToken.EMPTY_SOURCE = [ nil, nil ]

    // Constructs a New{@link CommonToken} as a copy of another {@link Token}.
    //
    // <p>
    // If {@code oldToken} is also a {@link CommonToken} instance, the newly
    // constructed token will share a reference to the {@link //text} field and
    // the {@link Pair} stored in {@link //source}. Otherwise, {@link //text} will
    // be assigned the result of calling {@link //GetText}, and {@link //source}
    // will be constructed from the result of {@link Token//GetTokenSource} and
    // {@link Token//GetInputStream}.</p>
    //
    // @param oldToken The token to copy.
    function clone() returns CommonToken {
        CommonToken t = newCommonToken(self.base.'source, self.base.tokenType, self.base.channel, self.base.'start, self.base.stop);
        t.base.tokenIndex = self.getTokenIndex();
        t.base.line = self.getLine();
        t.base.column = self.getColumn();
        // K41: Java copies the text field, so an unset text stays unset.
        t.base.text = self.base.text;
        return t;
    }
}

public function newCommonToken(TokenSourceCharStreamPair? 'source, int tokenType, int channel, int 'start, int stop) returns CommonToken {

    CommonToken t = new;
    t.base.'source = 'source;
    t.base.tokenType = tokenType;
    t.base.channel = channel;
    t.base.'start = 'start;
    t.base.stop = stop;
    t.base.tokenIndex = -1;

    TokenSource? tokenSource = (<TokenSourceCharStreamPair>t.base.'source).tokenSource;
    if tokenSource !is () {
        t.base.line = tokenSource.getLine();
        t.base.column = tokenSource.getCharPositionInLine();
    } else {
        t.base.column = -1;
    }
    return t;
}
