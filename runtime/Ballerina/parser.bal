// Copyright (c) 2012-2022 The ANTLR Project. All rights reserved.
// Use of this file is governed by the BSD 3-clause license that
// can be found in the LICENSE.txt file in the project root.

import ballerina/io;

// E40: getInterpreter returns the object type IATNSimulator, not the class ParserATNSimulator.
public type Parser object {
    *Recognizer;
    // Recognizer's methods, declared again so that other modules can call them through this
    // type once the package's compiled BIR is cached (E52, PORTING.md section 3.2). sempred,
    // precpred, action, addErrorListener, getErrorListenerDispatch and getATN are not:
    // declaring them again breaks the package's subtyping (E56); callers in other modules
    // reach them through Recognizer (D203).
    public function getLiteralNames() returns string[]?;
    public function getSymbolicNames() returns string[]?;
    public function getRuleNames() returns string[]?;
    public function getState() returns int;
    public function setState(int v);
    public function removeErrorListeners();
    public function hasError() returns boolean;
    public function getError() returns RecognitionException?;
    public function setError(RecognitionException? err);

    public function getInterpreter() returns IATNSimulator?;

    public function getTokenStream() returns TokenStream?;
    public function getTokenFactory() returns TokenFactory;
    public function getParserRuleContext() returns ParserRuleContext?;
    public function setParserRuleContext(ParserRuleContext? v);
    public function consume() returns Token;
    public function getParseListeners() returns ParseTreeListener[];

    public function getErrorHandler() returns ErrorStrategy;
    public function setErrorHandler(ErrorStrategy e);
    public function getInputStream() returns IntStream?;
    public function getCurrentToken() returns Token?;
    public function getExpectedTokens() returns IntervalSet;
    public function notifyErrorListeners(string msg, Token? offendingToken, RecognitionException? err);
    public function isExpectedToken(int symbol) returns boolean;
    public function getPrecedence() returns int;
    public function getRuleInvocationStack(ParserRuleContext? c) returns string[];
};

public class BaseParser {
    *Parser;

    public BaseRecognizer base = new;

    public ParserATNSimulator? interpreter = ();
    public boolean buildParseTrees = false;

    TokenStream? input = ();
    ErrorStrategy? errHandler = ();
    IntStack precedenceStack = [];
    ParserRuleContext? ctx = ();

    TraceListener? tracer = ();
    ParseTreeListener[]? parseListeners = ();
    int _SyntaxErrors = 0;
    // K17: Java's matchedEOF
    boolean matchedEOF = false;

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

    // reset the parser's state//
    public function reset() {
        TokenStream? input = self.input;
        if input !is () {
            input.seek(0);
        }
        (<ErrorStrategy>self.errHandler).reset(self);
        self.ctx = ();
        self._SyntaxErrors = 0;
        // K17: Java clears matchedEOF
        self.matchedEOF = false;
        self.setTrace(());
        self.precedenceStack = [];
        intStackPush(self.precedenceStack, 0);
        ParserATNSimulator? interpreter = self.interpreter;
        if interpreter !is () {
            interpreter.reset();
        }
    }

    public function getErrorHandler() returns ErrorStrategy {
        return <ErrorStrategy>self.errHandler;
    }

    public function setErrorHandler(ErrorStrategy e) {
        self.errHandler = e;
    }

    // Match current input symbol against {@code ttype}. If the symbol type
    // Matches, {@link ANTLRErrorStrategy//ReportMatch} and {@link //consume} are
    // called to complete the Match process.
    //
    // <p>If the symbol type does not Match,
    // {@link ANTLRErrorStrategy//recoverInline} is called on the current error
    // strategy to attempt recovery. If {@link //getBuildParseTree} is
    // {@code true} and the token index of the symbol returned by
    // {@link ANTLRErrorStrategy//recoverInline} is -1, the symbol is added to
    // the parse tree by calling {@link ParserRuleContext//addErrorNode}.</p>
    //
    // @param ttype the token type to Match
    // @return the Matched symbol
    // @panics RecognitionException if the current input symbol did not Match
    // {@code ttype} and the error strategy could not recover from the
    // mismatched symbol

    public function 'match(int ttype) returns Token? {

        Token? t = self.getCurrentToken();

        if (<Token>t).getTokenType() == ttype {
            // K17: Java records a matched EOF
            if ttype == TokenEOF {
                self.matchedEOF = true;
            }
            (<ErrorStrategy>self.errHandler).reportMatch(self);
            _ = self.consume();
        } else {
            t = (<ErrorStrategy>self.errHandler).recoverInline(self);
            if self.hasError() {
                return ();
            }
            if self.buildParseTrees && (<Token>t).getTokenIndex() == -1 {

                // we must have conjured up a new token during single token
                // insertion if it's not the current symbol
                _ = (<ParserRuleContext>self.ctx).addErrorNode(t);
            }
        }

        return t;
    }

    // Match current input symbol as a wildcard. If the symbol type Matches
    // (i.e. has a value greater than 0), {@link ANTLRErrorStrategy//ReportMatch}
    // and {@link //consume} are called to complete the Match process.
    //
    // <p>If the symbol type does not Match,
    // {@link ANTLRErrorStrategy//recoverInline} is called on the current error
    // strategy to attempt recovery. If {@link //getBuildParseTree} is
    // {@code true} and the token index of the symbol returned by
    // {@link ANTLRErrorStrategy//recoverInline} is -1, the symbol is added to
    // the parse tree by calling {@link ParserRuleContext//addErrorNode}.</p>
    //
    // @return the Matched symbol
    // @panics RecognitionException if the current input symbol did not Match
    // a wildcard and the error strategy could not recover from the mismatched
    // symbol

    public function matchWildcard() returns Token? {
        Token? t = self.getCurrentToken();
        if (<Token>t).getTokenType() > 0 {
            (<ErrorStrategy>self.errHandler).reportMatch(self);
            _ = self.consume();
        } else {
            t = (<ErrorStrategy>self.errHandler).recoverInline(self);
            // K3: Java's recoverInline throws here; Go went on without the check
            if self.hasError() {
                return ();
            }
            if self.buildParseTrees && (<Token>t).getTokenIndex() == -1 {
                // we must have conjured up a new token during single token
                // insertion if it's not the current symbol
                _ = (<ParserRuleContext>self.ctx).addErrorNode(t);
            }
        }
        return t;
    }

    public function getParserRuleContext() returns ParserRuleContext? {
        return self.ctx;
    }

    public function setParserRuleContext(ParserRuleContext? v) {
        self.ctx = v;
    }

    public function getParseListeners() returns ParseTreeListener[] {
        ParseTreeListener[]? parseListeners = self.parseListeners;
        if parseListeners is () {
            return [];
        }
        return parseListeners;
    }

    // AddParseListener registers listener to receive events during the parsing process.
    //
    // To support output-preserving grammar transformations (including but not
    // limited to left-recursion removal, automated left-factoring, and
    // optimized code generation), calls to listener methods during the parse
    // may differ substantially from calls made by
    // [ParseTreeWalker.DEFAULT] used after the parse is complete. In
    // particular, rule entry and exit events may occur in a different order
    // during the parse than after the parser. In addition, calls to certain
    // rule entry methods may be omitted.
    //
    // With the following specific exceptions, calls to listener events are
    // deterministic, i.e. for identical input the calls to listener
    // methods will be the same.
    //
    //   - Alterations to the grammar used to generate code may change the
    //     behavior of the listener calls.
    //   - Alterations to the command line options passed to ANTLR 4 when
    //     generating the parser may change the behavior of the listener calls.
    //   - Changing the version of the ANTLR Tool used to generate the parser
    //     may change the behavior of the listener calls.
    public function addParseListener(ParseTreeListener? 'listener) {
        if 'listener is () {
            panic error("listener");
        }
        ParseTreeListener[]? parseListeners = self.parseListeners;
        if parseListeners is () {
            self.parseListeners = ['listener];
        } else {
            parseListeners.push('listener);
        }
    }

    // RemoveParseListener removes listener from the list of parse listeners.
    //
    // If listener is nil or has not been added as a parse
    // listener, this func does nothing.
    public function removeParseListener(ParseTreeListener? 'listener) {

        ParseTreeListener[]? parseListeners = self.parseListeners;
        if parseListeners !is () {

            int idx = -1;
            foreach int i in 0 ..< parseListeners.length() {
                ParseTreeListener v = parseListeners[i];
                if v === 'listener {
                    idx = i;
                    break;
                }
            }

            if idx == -1 {
                return;
            }

            // remove the listener from the slice
            _ = parseListeners.remove(idx);

            if parseListeners.length() == 0 {
                self.parseListeners = ();
            }
        }
    }

    // Remove all parse listeners.
    function removeParseListeners() {
        self.parseListeners = ();
    }

    // TriggerEnterRuleEvent notifies all parse listeners of an enter rule event.
    public function triggerEnterRuleEvent() {
        ParseTreeListener[]? parseListeners = self.parseListeners;
        if parseListeners !is () {
            ParserRuleContext ctx = <ParserRuleContext>self.ctx;
            foreach ParseTreeListener 'listener in parseListeners {
                'listener.enterEveryRule(ctx);
                ctx.enterRule('listener);
            }
        }
    }

    // TriggerExitRuleEvent notifies any parse listeners of an exit rule event.
    public function triggerExitRuleEvent() {
        ParseTreeListener[]? parseListeners = self.parseListeners;
        if parseListeners !is () {
            // reverse order walk of listeners
            ParserRuleContext ctx = <ParserRuleContext>self.ctx;
            int l = parseListeners.length() - 1;

            foreach int i in 0 ..< parseListeners.length() {
                ParseTreeListener 'listener = parseListeners[l - i];
                ctx.exitRule('listener);
                'listener.exitEveryRule(ctx);
            }
        }
    }

    public function getInterpreter() returns IATNSimulator? {
        return self.interpreter;
    }

    public function getATN() returns ATN? {
        return (<ParserATNSimulator>self.interpreter).base.atn;
    }

    public function getTokenFactory() returns TokenFactory {
        return (<TokenSource>(<TokenStream>self.input).getTokenSource()).getTokenFactory();
    }

    // setTokenFactory is used to tell our token source and error strategy about a new way to create tokens.
    function setTokenFactory(TokenFactory factory) {
        (<TokenSource>(<TokenStream>self.input).getTokenSource()).setTokenFactory(factory);
    }

    // GetATNWithBypassAlts - the ATN with bypass alternatives is expensive to create, so we create it
    // lazily.
    public function getATNWithBypassAlts() {

        // TODO - Implement this?
        panic error("Not implemented!");

        //	serializedAtn := p.getSerializedATN()
        //	if (serializedAtn == nil) {
        //		panic("The current parser does not support an ATN with bypass alternatives.")
        //	}
        //	result := p.bypassAltsAtnCache[serializedAtn]
        //	if (result == nil) {
        //		deserializationOptions := NewATNDeserializationOptions(nil)
        //		deserializationOptions.generateRuleBypassTransitions = true
        //		result = NewATNDeserializer(deserializationOptions).deserialize(serializedAtn)
        //		p.bypassAltsAtnCache[serializedAtn] = result
        //	}
        //	return result
    }

    // The preferred method of getting a tree pattern. For example, here's a
    // sample use:
    //
    // <pre>
    // ParseTree t = parser.expr()
    // ParseTreePattern p = parser.compileParseTreePattern("&ltID&gt+0",
    // MyParser.RULE_expr)
    // ParseTreeMatch m = p.Match(t)
    // String id = m.Get("ID")
    // </pre>

    //goland:noinspection GoUnusedParameter
    function compileParseTreePattern(Lexer pattern, Lexer patternRuleIndex, Lexer lexer) {

        panic error("NewParseTreePatternMatcher not implemented!");
        //
        //	if (lexer == nil) {
        //		if (p.GetTokenStream() != nil) {
        //			tokenSource := p.GetTokenStream().GetTokenSource()
        //			if _, ok := tokenSource.(ILexer); ok {
        //				lexer = tokenSource
        //			}
        //		}
        //	}
        //	if (lexer == nil) {
        //		panic("Parser can't discover a lexer to use")
        //	}

        //	m := NewParseTreePatternMatcher(lexer, p)
        //	return m.compile(pattern, patternRuleIndex)
    }

    public function getInputStream() returns IntStream? {
        return self.getTokenStream();
    }

    public function setInputStream(TokenStream? input) {
        self.setTokenStream(input);
    }

    public function getTokenStream() returns TokenStream? {
        return self.input;
    }

    // SetTokenStream installs input as the token stream and resets the parser.
    public function setTokenStream(TokenStream? input) {
        self.input = ();
        self.reset();
        self.input = input;
    }

    // GetCurrentToken returns the current token at LT(1).
    //
    // [Match] needs to return the current input symbol, which gets put
    // into the label for the associated token ref e.g., x=ID.
    public function getCurrentToken() returns Token? {
        return (<TokenStream>self.input).LT(1);
    }

    public function notifyErrorListeners(string msg, Token? offendingToken0, RecognitionException? err) {
        // if offendingToken == nil { offendingToken = p.GetCurrentToken() }
        Token? offendingToken = offendingToken0 is () ? self.getCurrentToken() : offendingToken0;
        self._SyntaxErrors += 1;
        int line = (<Token>offendingToken).getLine();
        int column = (<Token>offendingToken).getColumn();
        ErrorListener 'listener = self.getErrorListenerDispatch();
        'listener.syntaxError(self, offendingToken, line, column, msg, err);
    }

    public function consume() returns Token {
        Token o = <Token>self.getCurrentToken();
        if o.getTokenType() != TokenEOF {
            (<IntStream>self.getInputStream()).consume();
        }
        ParseTreeListener[]? parseListeners = self.parseListeners;
        boolean hasListener = parseListeners !is () && parseListeners.length() > 0;
        if self.buildParseTrees || hasListener {
            if (<ErrorStrategy>self.errHandler).inErrorRecoveryMode(self) {
                ErrorNode node = (<ParserRuleContext>self.ctx).addErrorNode(o);
                if parseListeners !is () {
                    foreach ParseTreeListener l in parseListeners {
                        l.visitErrorNode(node);
                    }
                }

            } else {
                TerminalNode node = (<ParserRuleContext>self.ctx).addTokenNode(o);
                if parseListeners !is () {
                    foreach ParseTreeListener l in parseListeners {
                        l.visitTerminal(node);
                    }
                }
            }
            //        node.invokingState = p.state
        }

        return o;
    }

    function addContextToParseTree() {
        // add current context to parent if we have a parent
        if (<ParserRuleContext>self.ctx).getParent() !is () {
            _ = (<ParserRuleContext>(<ParserRuleContext>self.ctx).getParent()).addChild(self.ctx);
        }
    }

    public function enterRule(ParserRuleContext localctx, int state, int _p1) {
        self.setState(state);
        self.ctx = localctx;
        (<ParserRuleContext>self.ctx).setStart((<TokenStream>self.input).LT(1));
        if self.buildParseTrees {
            self.addContextToParseTree();
        }
        if self.parseListeners !is () {
            self.triggerEnterRuleEvent();
        }
    }

    public function exitRule() {
        // K17: after a matched EOF, Java's stop token is LT(1), the EOF token
        if self.matchedEOF {
            (<ParserRuleContext>self.ctx).setStop((<TokenStream>self.input).LT(1)); // LT(1) will be end of file
        } else {
            (<ParserRuleContext>self.ctx).setStop((<TokenStream>self.input).LT(-1)); // stop node is what we just matched
        }
        // trigger event on ctx, before it reverts to parent
        if self.parseListeners !is () {
            self.triggerExitRuleEvent();
        }
        self.setState((<ParserRuleContext>self.ctx).getInvokingState());
        if (<ParserRuleContext>self.ctx).getParent() !is () {
            self.ctx = <ParserRuleContext>(<ParserRuleContext>self.ctx).getParent();
        } else {
            self.ctx = ();
        }
    }

    public function enterOuterAlt(ParserRuleContext localctx, int altNum) {
        localctx.setAltNumber(altNum);
        // if we have a new localctx, make sure we replace existing ctx
        // that is previous child of parse tree
        if self.buildParseTrees && self.ctx !== localctx {
            if (<ParserRuleContext>self.ctx).getParent() !is () {
                (<ParserRuleContext>(<ParserRuleContext>self.ctx).getParent()).removeLastChild();
                _ = (<ParserRuleContext>(<ParserRuleContext>self.ctx).getParent()).addChild(localctx);
            }
        }
        self.ctx = localctx;
    }

    // Get the precedence level for the top-most precedence rule.
    //
    // @return The precedence level for the top-most precedence rule, or -1 if
    // the parser context is not nested within a precedence rule.

    public function getPrecedence() returns int {
        if self.precedenceStack.length() == 0 {
            return -1;
        }

        return self.precedenceStack[self.precedenceStack.length() - 1];
    }

    public function enterRecursionRule(ParserRuleContext localctx, int state, int _p1, int precedence) {
        self.setState(state);
        intStackPush(self.precedenceStack, precedence);
        self.ctx = localctx;
        (<ParserRuleContext>self.ctx).setStart((<TokenStream>self.input).LT(1));
        if self.parseListeners !is () {
            self.triggerEnterRuleEvent(); // simulates rule entry for
            // left-recursive rules
        }
    }

    //
    // Like {@link //EnterRule} but for recursive rules.

    public function pushNewRecursionContext(ParserRuleContext localctx, int state, int _p1) {
        ParserRuleContext previous = <ParserRuleContext>self.ctx;
        previous.setParent(localctx);
        previous.setInvokingState(state);
        previous.setStop((<TokenStream>self.input).LT(-1));

        self.ctx = localctx;
        (<ParserRuleContext>self.ctx).setStart(previous.getStart());
        if self.buildParseTrees {
            _ = (<ParserRuleContext>self.ctx).addChild(previous);
        }
        if self.parseListeners !is () {
            self.triggerEnterRuleEvent(); // simulates rule entry for
            // left-recursive rules
        }
    }

    public function unrollRecursionContexts(ParserRuleContext? parentCtx) {
        // Go: _, _ = p.precedenceStack.Pop() (both results ignored)
        if intStackPop(self.precedenceStack) is error {
            // an empty stack is ignored, as in Go
        }
        (<ParserRuleContext>self.ctx).setStop((<TokenStream>self.input).LT(-1));
        ParserRuleContext? retCtx = self.ctx; // save current ctx (return value)
        // unroll so ctx is as it was before call to recursive method
        if self.parseListeners !is () {
            while self.ctx !== parentCtx {
                self.triggerExitRuleEvent();
                // K53: Java's cast of a null parent ends the walk; Go's type assertion panicked
                self.ctx = <ParserRuleContext?>(<ParserRuleContext>self.ctx).getParent();
            }
        } else {
            self.ctx = parentCtx;
        }
        // hook into tree
        (<ParserRuleContext>retCtx).setParent(parentCtx);
        if self.buildParseTrees && parentCtx !is () {
            // add return ctx into invoking rule's tree
            _ = parentCtx.addChild(retCtx);
        }
    }

    public function getInvokingContext(int ruleIndex) returns ParserRuleContext? {
        ParserRuleContext? ctx = self.ctx;
        while ctx !is () {
            if ctx.getRuleIndex() == ruleIndex {
                return ctx;
            }
            // K53: Java's cast of a null parent ends the walk; Go's type assertion panicked
            ctx = <ParserRuleContext?>ctx.getParent();
        }
        return ();
    }

    public function precpred(RuleContext? _p1, int precedence) returns boolean {
        return precedence >= self.precedenceStack[self.precedenceStack.length() - 1];
    }

    //goland:noinspection GoUnusedParameter
    function inContext(ParserRuleContext? context) returns boolean {
        // TODO: useful in parser?
        return false;
    }

    // IsExpectedToken checks whether symbol can follow the current state in the
    // {ATN}. The behavior of p.method is equivalent to the following, but is
    // implemented such that the complete context-sensitive follow set does not
    // need to be explicitly constructed.
    //
    //	return getExpectedTokens().contains(symbol)
    public function isExpectedToken(int symbol) returns boolean {
        ATN atn = <ATN>(<ParserATNSimulator>self.interpreter).base.atn;
        ParserRuleContext? ctx = self.ctx;
        ATNState s = <ATNState>atn.states[self.base.state];
        IntervalSet following = atn.nextTokens(s, ());
        if following.contains(symbol) {
            return true;
        }
        if !following.contains(TokenEpsilon) {
            return false;
        }
        while ctx !is () && ctx.getInvokingState() >= 0 && following.contains(TokenEpsilon) {
            ATNState invokingState = <ATNState>atn.states[ctx.getInvokingState()];
            Transition rt = invokingState.getTransitions()[0];
            following = atn.nextTokens(<ATNState>(<RuleTransition>rt).followState, ());
            if following.contains(symbol) {
                return true;
            }
            // K53: Java's cast of a null parent ends the walk; Go's type assertion panicked
            ctx = <ParserRuleContext?>ctx.getParent();
        }
        if following.contains(TokenEpsilon) && symbol == TokenEOF {
            return true;
        }

        return false;
    }

    // GetExpectedTokens and returns the set of input symbols which could follow the current parser
    // state and context, as given by [GetState] and [GetContext],
    // respectively.
    public function getExpectedTokens() returns IntervalSet {
        return (<ATN>(<ParserATNSimulator>self.interpreter).base.atn).getExpectedTokens(self.base.state, self.ctx);
    }

    public function getExpectedTokensWithinCurrentRule() returns IntervalSet {
        ATN atn = <ATN>(<ParserATNSimulator>self.interpreter).base.atn;
        ATNState s = <ATNState>atn.states[self.base.state];
        return atn.nextTokens(s, ());
    }

    // GetRuleIndex get a rule's index (i.e., RULE_ruleName field) or -1 if not found.
    public function getRuleIndex(string ruleName) returns int {
        int? ruleIndex = self.getRuleIndexMap()[ruleName];
        if ruleIndex !is () {
            return ruleIndex;
        }

        return -1;
    }

    // GetRuleInvocationStack returns a list of the rule names in your parser instance
    // leading up to a call to the current rule. You could override if
    // you want more details such as the file/line info of where
    // in the ATN a rule is invoked.
    public function getRuleInvocationStack(ParserRuleContext? c0) returns string[] {
        // if c == nil { c = p.ctx }
        ParserRuleContext? c = c0 is () ? self.ctx : c0;
        string[] stack = [];
        while c !is () {
            // compute what follows who invoked us
            int ruleIndex = c.getRuleIndex();
            if ruleIndex < 0 {
                stack.push("n/a");
            } else {
                stack.push((<string[]>self.getRuleNames())[ruleIndex]);
            }

            Tree? vp = c.getParent();

            if vp is () {
                break;
            }

            c = <ParserRuleContext>vp;
        }
        return stack;
    }

    // GetDFAStrings returns a list of all DFA states used for debugging purposes
    public function getDFAStrings() returns string {
        return sprint((<ParserATNSimulator>self.interpreter).base.decisionToDFA_);
    }

    // DumpDFA prints the whole of the DFA for debugging
    public function dumpDFA() {
        boolean seenOne = false;
        foreach DFA dfa in (<ParserATNSimulator>self.interpreter).base.decisionToDFA_ {
            if dfa.len() > 0 {
                if seenOne {
                    io:println();
                }
                io:println("Decision " + dfa.decision.toString() + ":");
                io:print(dfa.toString(self.base.literalNames, self.base.symbolicNames));
                seenOne = true;
            }
        }
    }

    public function getSourceName() returns string {
        return self.base.grammarFileName;
    }

    // SetTrace installs a trace listener for the parse.
    //
    // During a parse it is sometimes useful to listen in on the rule entry and exit
    // events as well as token Matches. This is for quick and dirty debugging.
    public function setTrace(TraceListener? trace) {
        if trace is () {
            self.removeParseListener(self.tracer);
            self.tracer = ();
        } else {
            TraceListener? tracer = self.tracer;
            if tracer !is () {
                self.removeParseListener(tracer);
            }
            TraceListener newTracer = newTraceListener(self);
            self.tracer = newTracer;
            self.addParseListener(newTracer);
        }
    }
}

// NewBaseParser contains all the parsing support code to embed in parsers. Essentially most of it is error
// recovery stuff.
//
//goland:noinspection GoUnusedExportedFunction
public function newBaseParser(TokenStream? input) returns BaseParser {

    BaseParser p = new;

    p.base = newBaseRecognizer();

    // The input stream.
    p.input = ();

    // The error handling strategy for the parser. The default value is a new
    // instance of {@link DefaultErrorStrategy}.
    p.errHandler = newDefaultErrorStrategy();
    p.precedenceStack = [];
    intStackPush(p.precedenceStack, 0);

    // The ParserRuleContext object for the currently executing rule.
    // p.is always non-nil during the parsing process.
    p.ctx = ();

    // Specifies whether the parser should construct a parse tree during
    // the parsing process. The default value is {@code true}.
    p.buildParseTrees = true;

    // When setTrace(true) is called, a reference to the
    // TraceListener is stored here, so it can be easily removed in a
    // later call to setTrace(false). The listener itself is
    // implemented as a parser listener so p.field is not directly used by
    // other parser methods.
    p.tracer = ();

    // The list of ParseTreeListener listeners registered to receive
    // events during the parse.
    p.parseListeners = ();

    // The number of syntax errors Reported during parsing. p.value is
    // incremented each time NotifyErrorListeners is called.
    p._SyntaxErrors = 0;
    p.setInputStream(input);

    return p;
}

// This field maps from the serialized ATN string to the deserialized [ATN] with
// bypass alternatives.
//
// [ATNDeserializationOptions.isGenerateRuleBypassTransitions]
//
//goland:noinspection GoUnusedGlobalVariable
map<int> bypassAltsAtnCache = {};
