// Copyright (c) 2012-2022 The ANTLR Project. All rights reserved.
// Use of this file is governed by the BSD 3-clause license that
// can be found in the LICENSE.txt file in the project root.

import ballerina/io;

// A lexer is recognizer that draws input symbols from a character stream.
//  lexer grammars result in a subclass of this object. A Lexer object
//  uses simplified Match() and error recovery mechanisms in the interest
//  of speed.
///

public type Lexer object {
    *TokenSource;
    *Recognizer;

    public function emit() returns Token;

    public function setChannel(int v);
    public function pushMode(int m);
    public function popMode() returns int;
    public function setType(int t);
    public function setMode(int m);
};

public class BaseLexer {
    *Lexer;

    public BaseRecognizer base = new;

    public ILexerATNSimulator? interpreter = ();
    public int tokenStartCharIndex = 0;
    public int tokenStartLine = 0;
    public int tokenStartColumn = 0;
    public int actionType = 0;
    public Lexer? virt = (); // The most derived lexer implementation. Allows virtual method calls.

    CharStream? input = ();
    TokenFactory? factory = ();
    TokenSourceCharStreamPair? tokenFactorySourcePair = ();
    Token? token = ();
    boolean hitEOF = false;
    int channel = 0;
    int thetype = 0;
    IntStack modeStack = [];
    int mode = 0;
    string? text = ();

    // The methods promoted from the embedded *BaseRecognizer.
    function checkVersion(string toolVersion) => self.base.checkVersion(toolVersion);
    public function setError(RecognitionException? err) => self.base.setError(err);
    public function hasError() returns boolean => self.base.hasError();
    public function getError() returns RecognitionException? => self.base.getError();
    public function action(RuleContext? _localctx, int ruleIndex, int actionIndex) => self.base.action(_localctx, ruleIndex, actionIndex);
    public function addErrorListener(ErrorListener 'listener) => self.base.addErrorListener('listener);
    public function removeErrorListeners() => self.base.removeErrorListeners();
    public function getRuleNames() returns string[]? => self.base.getRuleNames();
    public function getTokenNames() returns string[]? => self.base.getTokenNames();
    public function getSymbolicNames() returns string[]? => self.base.getSymbolicNames();
    public function getLiteralNames() returns string[]? => self.base.getLiteralNames();
    public function getState() returns int => self.base.getState();
    public function setState(int v) => self.base.setState(v);
    public function getRuleIndexMap() returns map<int> => self.base.getRuleIndexMap();
    public function getTokenType(string tokenName) returns int => self.base.getTokenType(tokenName);
    public function getErrorHeader(RecognitionException e) returns string => self.base.getErrorHeader(e);
    public function getTokenErrorDisplay(Token? t) returns string => self.base.getTokenErrorDisplay(t);
    public function getErrorListenerDispatch() returns ErrorListener => self.base.getErrorListenerDispatch();
    public function sempred(RuleContext? _localctx, int ruleIndex, int actionIndex) returns boolean => self.base.sempred(_localctx, ruleIndex, actionIndex);
    public function precpred(RuleContext? localctx, int precedence) returns boolean => self.base.precpred(localctx, precedence);

    public function reset() {
        // wack Lexer state variables
        CharStream? input = self.input;
        if input !is () {
            input.seek(0); // rewind the input
        }
        self.token = ();
        self.thetype = TokenInvalidType;
        self.channel = TokenDefaultChannel;
        self.tokenStartCharIndex = -1;
        self.tokenStartColumn = -1;
        self.tokenStartLine = -1;
        // K23: Java's null text
        self.text = ();

        self.hitEOF = false;
        self.mode = LexerDefaultMode;
        self.modeStack = [];

        (<ILexerATNSimulator>self.interpreter).reset();
    }

    public function getInterpreter() returns ILexerATNSimulator? {
        return self.interpreter;
    }

    public function getInputStream() returns CharStream? {
        return self.input;
    }

    public function getSourceName() returns string {
        // K23: Java's input source name; Go returned b.GrammarFileName
        return (<CharStream>self.input).getSourceName();
    }

    public function setChannel(int v) {
        self.channel = v;
    }

    public function getTokenFactory() returns TokenFactory {
        return <TokenFactory>self.factory;
    }

    public function setTokenFactory(TokenFactory f) {
        self.factory = f;
    }

    function safeMatch() returns int {
        // Q3b: the match chain returns the exception where Go's panics, and Go's
        // deferred recover is this test (e.(RecognitionException)).
        int|RecognitionException r = (<ILexerATNSimulator>self.interpreter).'match(<CharStream>self.input, self.mode);
        if r is RecognitionException {
            self.notifyListeners(r); // Report error
            self.recover(r);
            return LexerSkip; // default
        }

        return r;
    }

    // NextToken returns a token from the lexer input source i.e., Match a token on the source char stream.
    public function nextToken() returns Token {
        if self.input is () {
            panic error("NextToken requires a non-nil input stream.");
        }

        int tokenStartMarker = (<CharStream>self.input).mark();

        // previously in finally block
        // Go: defer func() { b.input.Release(tokenStartMarker) }(), run before each return below
        //	// make sure we release marker after Match or
        //	// unbuffered char stream will keep buffering

        while true {
            if self.hitEOF {
                _ = self.emitEOF();
                (<CharStream>self.input).release(tokenStartMarker);
                return <Token>self.token;
            }
            self.token = ();
            self.channel = TokenDefaultChannel;
            self.tokenStartCharIndex = (<CharStream>self.input).index();
            self.tokenStartColumn = (<ILexerATNSimulator>self.interpreter).getCharPositionInLine();
            self.tokenStartLine = (<ILexerATNSimulator>self.interpreter).getLine();
            // K23: Java's null text
            self.text = ();
            boolean continueOuter = false;
            while true {
                self.thetype = TokenInvalidType;

                int ttype = self.safeMatch(); // Defaults to LexerSkip

                if (<CharStream>self.input).LA(1) == TokenEOF {
                    self.hitEOF = true;
                }
                if self.thetype == TokenInvalidType {
                    self.thetype = ttype;
                }
                if self.thetype == LexerSkip {
                    continueOuter = true;
                    break;
                }
                if self.thetype != LexerMore {
                    break;
                }
            }

            if continueOuter {
                continue;
            }
            if self.token is () {
                _ = (<Lexer>self.virt).emit();
            }
            (<CharStream>self.input).release(tokenStartMarker);
            return <Token>self.token;
        }
    }

    // Skip instructs the lexer to Skip creating a token for current lexer rule
    // and look for another token. [NextToken] knows to keep looking when
    // a lexer rule finishes with token set to [SKIPTOKEN]. Recall that
    // if token==nil at end of any token rule, it creates one for you
    // and emits it.
    public function skip() {
        self.thetype = LexerSkip;
    }

    public function more() {
        self.thetype = LexerMore;
    }

    // SetMode changes the lexer to a new mode. The lexer will use this mode from hereon in and the rules for that mode
    // will be in force.
    public function setMode(int m) {
        self.mode = m;
    }

    // PushMode saves the current lexer mode so that it can be restored later. See [PopMode], then sets the
    // current lexer mode to the supplied mode m.
    public function pushMode(int m) {
        if runtimeConfig.lexerATNSimulatorDebug {
            io:println("pushMode " + m.toString());
        }
        intStackPush(self.modeStack, self.mode);
        self.mode = m;
    }

    // PopMode restores the lexer mode saved by a call to [PushMode]. It is a panic error if there is no saved mode to
    // return to.
    public function popMode() returns int {
        if self.modeStack.length() == 0 {
            panic error("Empty Stack");
        }
        if runtimeConfig.lexerATNSimulatorDebug {
            io:println("popMode back to " + sprintSlice(self.modeStack.slice(0, self.modeStack.length() - 1)));
        }
        int|error p = intStackPop(self.modeStack);
        int i = p is error ? 0 : p;
        self.mode = i;
        return self.mode;
    }

    function inputStream() returns CharStream? {
        return self.input;
    }

    // SetInputStream resets the lexer input stream and associated lexer state.
    public function setInputStream(CharStream? input) {
        self.input = ();
        TokenSourceCharStreamPair p1 = new;
        p1.tokenSource = self;
        p1.charStream = self.input;
        self.tokenFactorySourcePair = p1;
        self.reset();
        self.input = input;
        TokenSourceCharStreamPair p2 = new;
        p2.tokenSource = self;
        p2.charStream = self.input;
        self.tokenFactorySourcePair = p2;
    }

    public function getTokenSourceCharStreamPair() returns TokenSourceCharStreamPair? {
        return self.tokenFactorySourcePair;
    }

    // EmitToken by default does not support multiple emits per [NextToken] invocation
    // for efficiency reasons. Subclass and override this func, [NextToken],
    // and [GetToken] (to push tokens into a list and pull from that list
    // rather than a single variable as this implementation does).
    public function emitToken(Token token) {
        self.token = token;
    }

    // Emit is the standard method called to automatically emit a token at the
    // outermost lexical rule. The token object should point into the
    // char buffer start..stop. If there is a text override in 'text',
    // use that to set the token's text. Override this method to emit
    // custom [Token] objects or provide a new factory.
    // /
    public function emit() returns Token {
        Token t = (<TokenFactory>self.factory).create(self.tokenFactorySourcePair, self.thetype, self.text, self.channel, self.tokenStartCharIndex, self.getCharIndex() - 1, self.tokenStartLine, self.tokenStartColumn);
        self.emitToken(t);
        return t;
    }

    // EmitEOF emits an EOF token. By default, this is the last token emitted
    public function emitEOF() returns Token {
        int cpos = self.getCharPositionInLine();
        int lpos = self.getLine();
        // K23: Java passes a null text where Go passes ""
        Token eof = (<TokenFactory>self.factory).create(self.tokenFactorySourcePair, TokenEOF, (), TokenDefaultChannel, (<CharStream>self.input).index(), (<CharStream>self.input).index() - 1, lpos, cpos);
        self.emitToken(eof);
        return eof;
    }

    // GetCharPositionInLine returns the current position in the current line as far as the lexer is concerned.
    public function getCharPositionInLine() returns int {
        return (<ILexerATNSimulator>self.interpreter).getCharPositionInLine();
    }

    public function getLine() returns int {
        return (<ILexerATNSimulator>self.interpreter).getLine();
    }

    public function getType() returns int {
        return self.thetype;
    }

    public function setType(int t) {
        self.thetype = t;
    }

    // GetCharIndex returns the index of the current character of lookahead
    public function getCharIndex() returns int {
        return (<CharStream>self.input).index();
    }

    // GetText returns the text Matched so far for the current token or any text override.
    public function getText() returns string {
        // K23: Java tests for null; Go tested b.text != ""
        string? text = self.text;
        if text !is () {
            return text;
        }

        return (<ILexerATNSimulator>self.interpreter).getText(<CharStream>self.input);
    }

    // SetText sets the complete text of this token; it wipes any previous changes to the text.
    public function setText(string text) {
        self.text = text;
    }

    // GetATN returns the ATN used by the lexer.
    public function getATN() returns ATN? {
        return (<ILexerATNSimulator>self.interpreter).ATN();
    }

    // GetAllTokens returns a list of all [Token] objects in input char stream.
    // Forces a load of all tokens that can be made from the input char stream.
    //
    // Does not include EOF token.
    public function getAllTokens() returns Token[] {
        Lexer vl = <Lexer>self.virt;
        Token[] tokens = [];
        Token t = vl.nextToken();
        while t.getTokenType() != TokenEOF {
            tokens.push(t);
            t = vl.nextToken();
        }
        return tokens;
    }

    function notifyListeners(RecognitionException e) {
        int 'start = self.tokenStartCharIndex;
        int stop = (<CharStream>self.input).index();
        string text = (<CharStream>self.input).getTextFromInterval(newInterval('start, stop));
        // K23: Java escapes the text with getErrorDisplay
        string msg = "token recognition error at: '" + self.getErrorDisplay(text) + "'";
        ErrorListener 'listener = self.getErrorListenerDispatch();
        'listener.syntaxError(self, (), self.tokenStartLine, self.tokenStartColumn, msg, e);
    }

    // K23: Java's getErrorDisplay(String), added; Java appends getErrorDisplay(c) for each
    // UTF-16 char, which gives the same text as this loop over code points (K29)
    function getErrorDisplay(string s) returns string {
        string[] buf = [];
        foreach int c in s.toCodePointInts() {
            buf.push(self.getErrorDisplayForChar(c));
        }
        return string:'join("", ...buf);
    }

    function getErrorDisplayForChar(int c) returns string {
        if c == TokenEOF {
            return "<EOF>";
        } else if c == 10 { // '\n'
            return "\\n";
        } else if c == 9 { // '\t'
            return "\\t";
        } else if c == 13 { // '\r'
            return "\\r";
        } else {
            return stringFromRune(c);
        }
    }

    function getCharErrorDisplay(int c) returns string {
        return "'" + self.getErrorDisplayForChar(c) + "'";
    }

    // Recover can normally Match any char in its vocabulary after Matching
    // a token, so here we do the easy thing and just kill a character and hope
    // it all works out. You can instead use the rule invocation stack
    // to do sophisticated error recovery if you are in a fragment rule.
    //
    // In general, lexers should not need to recover and should have rules that cover any eventuality, such as
    // a character that makes no sense to the recognizer.
    public function recover(RecognitionException re) {
        if (<CharStream>self.input).LA(1) != TokenEOF {
            if re is LexerNoViableAltException {
                // Skip a char and try again
                (<ILexerATNSimulator>self.interpreter).consume(<CharStream>self.input);
            } else {
                // TODO: Do we lose character or line position information?
                (<CharStream>self.input).consume();
            }
        }
    }
}

public function newBaseLexer(CharStream? input) returns BaseLexer {

    BaseLexer lexer = new;

    lexer.base = newBaseRecognizer();

    lexer.input = input;
    lexer.factory = CommonTokenFactoryDEFAULT;
    TokenSourceCharStreamPair pair = new;
    pair.tokenSource = lexer;
    pair.charStream = input;
    lexer.tokenFactorySourcePair = pair;

    lexer.virt = lexer;

    lexer.interpreter = (); // child classes must populate it

    // The goal of all lexer rules/methods is to create a token object.
    // l is an instance variable as multiple rules may collaborate to
    // create a single token. NextToken will return l object after
    // Matching lexer rule(s). If you subclass to allow multiple token
    // emissions, then set l to the last token to be Matched or
    // something non nil so that the auto token emit mechanism will not
    // emit another token.
    lexer.token = ();

    // What character index in the stream did the current token start at?
    // Needed, for example, to get the text for current token. Set at
    // the start of NextToken.
    lexer.tokenStartCharIndex = -1;

    // The line on which the first character of the token resides///
    lexer.tokenStartLine = -1;

    // The character position of first character within the line///
    lexer.tokenStartColumn = -1;

    // Once we see EOF on char stream, next token will be EOF.
    // If you have DONE : EOF  then you see DONE EOF.
    lexer.hitEOF = false;

    // The channel number for the current token///
    lexer.channel = TokenDefaultChannel;

    // The token type for the current token///
    lexer.thetype = TokenInvalidType;

    lexer.modeStack = [];
    lexer.mode = LexerDefaultMode;

    // You can set the text for the current token to override what is in
    // the input char buffer. Use setText() or can set l instance var.
    // /
    // K23: Java's null text; Go set ""
    lexer.text = ();

    return lexer;
}

public const int LexerDefaultMode = 0;
public const int LexerMore = -2;
public const int LexerSkip = -3;

//goland:noinspection GoUnusedConst
public const int LexerDefaultTokenChannel = TokenDefaultChannel;
public const int LexerHidden = TokenHiddenChannel;
public const int LexerMinCharValue = 0x0000;
public const int LexerMaxCharValue = 0x10FFFF;
