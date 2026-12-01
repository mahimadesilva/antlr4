// Copyright (c) 2012-2022 The ANTLR Project. All rights reserved.
// Use of this file is governed by the BSD 3-clause license that
// can be found in the LICENSE.txt file in the project root.

// TokenFactory creates CommonToken objects.
public type TokenFactory object {
    public function create(TokenSourceCharStreamPair? 'source, int ttype, string? text, int channel, int 'start, int stop, int line, int column) returns Token;
};

// CommonTokenFactory is the default TokenFactory implementation.
public class CommonTokenFactory {
    *TokenFactory;

    // copyText indicates whether CommonToken.setText should be called after
    // constructing tokens to explicitly set the text. This is useful for cases
    // where the input stream might not be able to provide arbitrary substrings of
    // text from the input after the lexer creates a token (e.g. the
    // implementation of CharStream.GetText in UnbufferedCharStream panics an
    // UnsupportedOperationException). Explicitly setting the token text allows
    // Token.GetText to be called at any time regardless of the input stream
    // implementation.
    //
    // The default value is false to avoid the performance and memory overhead of
    // copying text for every token unless explicitly requested.
    boolean copyText = false;

    public function create(TokenSourceCharStreamPair? 'source, int ttype, string? text, int channel, int 'start, int stop, int line, int column) returns Token {
        CommonToken t = newCommonToken('source, ttype, channel, 'start, stop);

        t.base.line = line;
        t.base.column = column;

        // K41/K23: Java tests for null (no text given); Go tests for "".
        if text !is () {
            t.setText(text);
        } else if self.copyText {
            CharStream? charStream = (<TokenSourceCharStreamPair>'source).charStream;
            if charStream !is () {
                t.setText(charStream.getTextFromInterval(newInterval('start, stop)));
            }
        }

        return t;
    }

    function createThin(int ttype, string text) returns Token {
        CommonToken t = newCommonToken((), ttype, TokenDefaultChannel, -1, -1);
        t.setText(text);

        return t;
    }
}

public function newCommonTokenFactory(boolean copyText) returns CommonTokenFactory {
    CommonTokenFactory f = new;
    f.copyText = copyText;
    return f;
}

// CommonTokenFactoryDEFAULT is the default CommonTokenFactory. It does not
// explicitly copy token text when constructing tokens.
public CommonTokenFactory CommonTokenFactoryDEFAULT = newCommonTokenFactory(false);
