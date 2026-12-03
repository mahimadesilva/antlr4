// Copyright (c) 2012-2022 The ANTLR Project. All rights reserved.
// Use of this file is governed by the BSD 3-clause license that
// can be found in the LICENSE.txt file in the project root.

// CommonTokenStream is an implementation of TokenStream that loads tokens from
// a TokenSource on-demand and places the tokens in a buffer to provide access
// to any previous token by index. This token stream ignores the value of
// Token.getChannel. If your parser requires the token stream filter tokens to
// only those on a particular channel, such as Token.DEFAULT_CHANNEL or
// Token.HIDDEN_CHANNEL, use a filtering token stream such a CommonTokenStream.
public class CommonTokenStream {
    *TokenStream;

    int channel = 0;

    // fetchedEOF indicates whether the Token.EOF token has been fetched from
    // tokenSource and added to tokens. This field improves performance for the
    // following cases:
    //
    // consume: The lookahead check in consume to preven consuming the EOF symbol is
    // optimized by checking the values of fetchedEOF and p instead of calling LA.
    //
    // fetch: The check to prevent adding multiple EOF symbols into tokens is
    // trivial with bt field.
    boolean fetchedEOF = false;

    // index into [tokens] of the current token (next token to consume).
    // tokens[p] should be LT(1). It is set to -1 when the stream is first
    // constructed or when SetTokenSource is called, indicating that the first token
    // has not yet been fetched from the token source. For additional information,
    // see the documentation of [IntStream] for a description of initializing methods.
    int index_ = 0;

    // tokenSource is the [TokenSource] from which tokens for the bt stream are
    // fetched.
    TokenSource? tokenSource = ();

    // tokens contains all tokens fetched from the token source. The list is considered a
    // complete view of the input once fetchedEOF is set to true.
    Token[] tokens = [];

    // GetAllTokens returns all tokens currently pulled from the token source.
    public function getAllTokens() returns Token[] {
        return self.tokens;
    }

    public function mark() returns int {
        return 0;
    }

    public function release(int _p1) {
    }

    public function reset() {
        // K21: Java's reset only seeks; Go also cleared the buffer:
        // c.fetchedEOF = false
        // c.tokens = make([]Token, 0)
        self.seek(0);
    }

    public function seek(int index) {
        self.lazyInit();
        self.index_ = self.adjustSeekIndex(index);
    }

    public function get(int index) returns Token {
        self.lazyInit();

        return self.tokens[index];
    }

    public function consume() {
        boolean SkipEOFCheck = false;

        if self.index_ >= 0 {
            if self.fetchedEOF {
                // The last token in tokens is EOF. Skip the check if p indexes any fetched.
                // token except the last.
                SkipEOFCheck = self.index_ < self.tokens.length() - 1;
            } else {
                // No EOF token in tokens. Skip the check if p indexes a fetched token.
                SkipEOFCheck = self.index_ < self.tokens.length();
            }
        } else {
            // Not yet initialized
            SkipEOFCheck = false;
        }

        if !SkipEOFCheck && self.LA(1) == TokenEOF {
            panic error("cannot consume EOF");
        }

        if self.sync(self.index_ + 1) {
            self.index_ = self.adjustSeekIndex(self.index_ + 1);
        }
    }

    // Sync makes sure index i in tokens has a token and returns true if a token is
    // located at index i and otherwise false.
    public function sync(int i) returns boolean {
        int n = i - self.tokens.length() + 1; // How many more elements do we need?

        if n > 0 {
            int fetched = self.fetch(n);
            return fetched >= n;
        }

        return true;
    }

    // fetch adds n elements to buffer and returns the actual number of elements
    // added to the buffer.
    function fetch(int n) returns int {
        if self.fetchedEOF {
            return 0;
        }

        foreach int i in 0 ..< n {
            Token t = (<TokenSource>self.tokenSource).nextToken();

            t.setTokenIndex(self.tokens.length());
            self.tokens.push(t);

            if t.getTokenType() == TokenEOF {
                self.fetchedEOF = true;

                return i + 1;
            }
        }

        return n;
    }

    // GetTokens gets all tokens from start to stop inclusive.
    public function getTokens(int 'start, int stop0, IntervalSet? types) returns Token[]? {
        int stop = stop0;
        if 'start < 0 || stop < 0 {
            return ();
        }

        self.lazyInit();

        Token[] subset = [];

        if stop >= self.tokens.length() {
            stop = self.tokens.length() - 1;
        }

        // K21: Java's loop includes stop (Go: i < stop)
        foreach int i in 'start ..< stop + 1 {
            Token t = self.tokens[i];

            if t.getTokenType() == TokenEOF {
                break;
            }

            if types is () || types.contains(t.getTokenType()) {
                subset.push(t);
            }
        }

        return subset;
    }

    public function LA(int i) returns int {
        return (<Token>self.LT(i)).getTokenType();
    }

    function lazyInit() {
        if self.index_ == -1 {
            self.setup();
        }
    }

    function setup() {
        _ = self.sync(0);
        self.index_ = self.adjustSeekIndex(0);
    }

    public function getTokenSource() returns TokenSource? {
        return self.tokenSource;
    }

    // SetTokenSource resets the c token stream by setting its token source.
    public function setTokenSource(TokenSource tokenSource) {
        self.tokenSource = tokenSource;
        self.tokens = [];
        self.index_ = -1;
        self.fetchedEOF = false;
    }

    // NextTokenOnChannel returns the index of the next token on channel given a
    // starting index. Returns i if tokens[i] is on channel. Returns -1 if there are
    // no tokens on channel between 'i' and [TokenEOF].
    public function nextTokenOnChannel(int i0, int channel) returns int {
        int i = i0;
        _ = self.sync(i);

        if i >= self.tokens.length() {
            return -1;
        }

        Token token = self.tokens[i];

        // K21: the channel parameter, as in Java (Go: c.channel)
        while token.getChannel() != channel {
            if token.getTokenType() == TokenEOF {
                return -1;
            }

            i += 1;
            _ = self.sync(i);
            token = self.tokens[i];
        }

        return i;
    }

    // previousTokenOnChannel returns the index of the previous token on channel
    // given a starting index. Returns i if tokens[i] is on channel. Returns -1 if
    // there are no tokens on channel between i and 0.
    function previousTokenOnChannel(int i0, int channel) returns int {
        int i = i0;
        // K21: Java's sync and EOF handling. Go:
        // for i >= 0 && c.tokens[i].GetChannel() != channel {
        //     i--
        // }
        _ = self.sync(i);
        if i >= self.size() {
            // the EOF token is on every channel
            return self.size() - 1;
        }

        while i >= 0 {
            Token token = self.tokens[i];
            if token.getTokenType() == TokenEOF || token.getChannel() == channel {
                return i;
            }

            i -= 1;
        }

        return i;
    }

    // GetHiddenTokensToRight collects all tokens on a specified channel to the
    // right of the current token up until we see a token on DEFAULT_TOKEN_CHANNEL
    // or EOF. If channel is -1, it finds any non-default channel token.
    public function getHiddenTokensToRight(int tokenIndex, int channel) returns Token[]? {
        self.lazyInit();

        if tokenIndex < 0 || tokenIndex >= self.tokens.length() {
            panic error(tokenIndex.toString() + " not in 0.." + (self.tokens.length() - 1).toString());
        }

        int nextOnChannel = self.nextTokenOnChannel(tokenIndex + 1, LexerDefaultTokenChannel);
        int 'from = tokenIndex + 1;

        // If no onChannel to the right, then nextOnChannel == -1, so set 'to' to the last token
        int to;

        if nextOnChannel == -1 {
            to = self.tokens.length() - 1;
        } else {
            to = nextOnChannel;
        }

        return self.filterForChannel('from, to, channel);
    }

    // GetHiddenTokensToLeft collects all tokens on channel to the left of the
    // current token until we see a token on DEFAULT_TOKEN_CHANNEL. If channel is
    // -1, it finds any non default channel token.
    public function getHiddenTokensToLeft(int tokenIndex, int channel) returns Token[]? {
        self.lazyInit();

        if tokenIndex < 0 || tokenIndex >= self.tokens.length() {
            panic error(tokenIndex.toString() + " not in 0.." + (self.tokens.length() - 1).toString());
        }

        int prevOnChannel = self.previousTokenOnChannel(tokenIndex - 1, LexerDefaultTokenChannel);

        if prevOnChannel == tokenIndex - 1 {
            return ();
        }

        // If there are none on channel to the left and prevOnChannel == -1 then from = 0
        int 'from = prevOnChannel + 1;
        int to = tokenIndex - 1;

        return self.filterForChannel('from, to, channel);
    }

    function filterForChannel(int left, int right, int channel) returns Token[]? {
        Token[] hidden = [];

        foreach int i in left ..< right + 1 {
            Token t = self.tokens[i];

            if channel == -1 {
                if t.getChannel() != LexerDefaultTokenChannel {
                    hidden.push(t);
                }
            } else if t.getChannel() == channel {
                hidden.push(t);
            }
        }

        if hidden.length() == 0 {
            return ();
        }

        return hidden;
    }

    public function getSourceName() returns string {
        return (<TokenSource>self.tokenSource).getSourceName();
    }

    public function size() returns int {
        return self.tokens.length();
    }

    public function index() returns int {
        return self.index_;
    }

    public function getAllText() returns string {
        self.fill();
        return self.getTextFromInterval(newInterval(0, self.tokens.length() - 1));
    }

    public function getTextFromTokens(Token? 'start, Token? end) returns string {
        if 'start is () || end is () {
            return "";
        }

        return self.getTextFromInterval(newInterval('start.getTokenIndex(), end.getTokenIndex()));
    }

    public function getTextFromRuleContext(RuleContext interval) returns string {
        return self.getTextFromInterval(interval.getSourceInterval());
    }

    public function getTextFromInterval(Interval interval) returns string {
        self.lazyInit();
        _ = self.sync(interval.stop);

        int 'start = interval.'start;
        int stop = interval.stop;

        if 'start < 0 || stop < 0 {
            return "";
        }

        if stop >= self.tokens.length() {
            stop = self.tokens.length() - 1;
        }

        string[] s = [];

        foreach int i in 'start ..< stop + 1 {
            Token t = self.tokens[i];

            if t.getTokenType() == TokenEOF {
                break;
            }

            s.push(t.getText());
        }

        return string:'join("", ...s);
    }

    // Fill gets all tokens from the lexer until EOF.
    public function fill() {
        self.lazyInit();

        while self.fetch(1000) == 1000 {
            continue;
        }
    }

    function adjustSeekIndex(int i) returns int {
        return self.nextTokenOnChannel(i, self.channel);
    }

    public function LB(int k) returns Token? {
        if k == 0 || self.index_ - k < 0 {
            return ();
        }

        int i = self.index_;
        int n = 1;

        // Find k good tokens looking backward
        while n <= k {
            // Skip off-channel tokens
            i = self.previousTokenOnChannel(i - 1, self.channel);
            n += 1;
        }

        if i < 0 {
            return ();
        }

        return self.tokens[i];
    }

    public function LT(int k) returns Token? {
        self.lazyInit();

        if k == 0 {
            return ();
        }

        if k < 0 {
            return self.LB(-k);
        }

        int i = self.index_;
        int n = 1; // We know tokens[n] is valid

        // Find k good tokens
        while n < k {
            // Skip off-channel tokens, but make sure to not look past EOF
            if self.sync(i + 1) {
                i = self.nextTokenOnChannel(i + 1, self.channel);
            }

            n += 1;
        }

        return self.tokens[i];
    }

    // getNumberOfOnChannelTokens counts EOF once.
    function getNumberOfOnChannelTokens() returns int {
        int n = 0;

        self.fill();

        foreach int i in 0 ..< self.tokens.length() {
            Token t = self.tokens[i];

            if t.getChannel() == self.channel {
                n += 1;
            }

            if t.getTokenType() == TokenEOF {
                break;
            }
        }

        return n;
    }
}

// NewCommonTokenStream creates a new CommonTokenStream instance using the supplied lexer to produce
// tokens and will pull tokens from the given lexer channel.
public function newCommonTokenStream(Lexer lexer, int channel) returns CommonTokenStream {
    CommonTokenStream c = new;
    c.channel = channel;
    c.index_ = -1;
    c.tokenSource = lexer;
    c.tokens = [];
    return c;
}
