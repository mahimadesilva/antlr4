// Copyright (c) 2012-2022 The ANTLR Project. All rights reserved.
// Use of this file is governed by the BSD 3-clause license that
// can be found in the LICENSE.txt file in the project root.

import ballerina/io;

// reset is public, as Java's is, so that a class in another module can include this type
// (Q2 constraint 4, D213).
public type ErrorStrategy object {
    public function reset(Parser recognizer);
    public function recoverInline(Parser recognizer) returns Token?;
    public function recover(Parser recognizer, RecognitionException e);
    public function sync(Parser recognizer);
    public function inErrorRecoveryMode(Parser recognizer) returns boolean;
    public function reportError(Parser recognizer, RecognitionException e);
    public function reportMatch(Parser recognizer);
};

// DefaultErrorStrategy is the default implementation of ANTLRErrorStrategy used for
// error reporting and recovery in ANTLR parsers.
public class DefaultErrorStrategy {
    *ErrorStrategy;
    // var _ ErrorStrategy = &DefaultErrorStrategy{}

    boolean errorRecoveryMode = false;
    int lastErrorIndex = 0;
    IntervalSet? lastErrorStates = ();
    // K16: Java's nextTokensContext and nextTokensState, which sync saves where the next
    // tokens include epsilon and recoverInline gives to the InputMisMatchException.
    ParserRuleContext? nextTokensContext = ();
    int nextTokensState = 0;

    // <p>The default implementation simply calls {@link //endErrorCondition} to
    // ensure that the handler is not in error recovery mode.</p>
    public function reset(Parser recognizer) {
        self.endErrorCondition(recognizer);
    }

    // This method is called to enter error recovery mode when a recognition
    // exception is Reported.
    function beginErrorCondition(Parser _p1) {
        self.errorRecoveryMode = true;
    }

    public function inErrorRecoveryMode(Parser _p1) returns boolean {
        return self.errorRecoveryMode;
    }

    // This method is called to leave error recovery mode after recovering from
    // a recognition exception.
    function endErrorCondition(Parser _p1) {
        self.errorRecoveryMode = false;
        self.lastErrorStates = ();
        self.lastErrorIndex = -1;
    }

    // ReportMatch is the default implementation of error matching and simply calls endErrorCondition.
    public function reportMatch(Parser recognizer) {
        self.endErrorCondition(recognizer);
    }

    // ReportError is the default implementation of error reporting.
    // It returns immediately if the handler is already
    // in error recovery mode. Otherwise, it calls [beginErrorCondition]
    // and dispatches the Reporting task based on the runtime type of e
    // according to the following table.
    //
    //		 [NoViableAltException]     : Dispatches the call to [ReportNoViableAlternative]
    //		 [InputMisMatchException]   : Dispatches the call to [ReportInputMisMatch]
    //	  [FailedPredicateException] : Dispatches the call to [ReportFailedPredicate]
    //	  All other types            : Calls [NotifyErrorListeners] to Report the exception
    public function reportError(Parser recognizer, RecognitionException e) {
        // if we've already Reported an error and have not Matched a token
        // yet successfully, don't Report any errors.
        if self.inErrorRecoveryMode(recognizer) {
            return; // don't Report spurious errors
        }
        self.beginErrorCondition(recognizer);

        if e is NoViableAltException {
            self.reportNoViableAlternative(recognizer, e);
        } else if e is InputMisMatchException {
            self.reportInputMisMatch(recognizer, e);
        } else if e is FailedPredicateException {
            self.reportFailedPredicate(recognizer, e);
        } else {
            // K25: Java prints to stderr; Go printed to stdout. The class name is the type
            // name without the "typedesc " prefix (Q20, E29, E32).
            string typeName = (typeof e).toString();
            if typeName.startsWith("typedesc ") {
                typeName = typeName.substring(9);
            }
            io:fprintln(io:stderr, "unknown recognition error type: " + typeName);
            //            fmt.Println(e.stack)
            recognizer.notifyErrorListeners(e.getMessage(), e.getOffendingToken(), e);
        }
    }

    // Recover is the default recovery implementation.
    // It reSynchronizes the parser by consuming tokens until we find one in the reSynchronization set -
    // loosely the set of tokens that can follow the current rule.
    public function recover(Parser recognizer, RecognitionException _p1) {

        IntervalSet? lastErrorStates = self.lastErrorStates;
        if self.lastErrorIndex == (<IntStream>recognizer.getInputStream()).index() &&
            lastErrorStates !is () && lastErrorStates.contains(recognizer.getState()) {
            // uh oh, another error at same token index and previously-Visited
            // state in ATN must be a case where LT(1) is in the recovery
            // token set so nothing got consumed. Consume a single token
            // at least to prevent an infinite loop d is a failsafe.
            _ = recognizer.consume();
        }
        self.lastErrorIndex = (<IntStream>recognizer.getInputStream()).index();
        if self.lastErrorStates is () {
            self.lastErrorStates = newIntervalSet();
        }
        (<IntervalSet>self.lastErrorStates).addOne(recognizer.getState());
        IntervalSet followSet = self.getErrorRecoverySet(recognizer);
        self.consumeUntil(recognizer, followSet);
    }

    // Sync is the default implementation of error strategy synchronization.
    //
    // This Sync makes sure that the current lookahead symbol is consistent with what were expecting
    // at this point in the [ATN]. You can call this anytime but ANTLR only
    // generates code to check before sub-rules/loops and each iteration.
    //
    // Implements [Jim Idle]'s magic Sync mechanism in closures and optional
    // sub-rules. E.g.:
    //
    //	a    : Sync ( stuff Sync )*
    //	Sync : {consume to what can follow Sync}
    //
    // At the start of a sub-rule upon error, Sync performs single
    // token deletion, if possible. If it can't do that, it bails on the current
    // rule and uses the default error recovery, which consumes until the
    // reSynchronization set of the current rule.
    //
    // If the sub-rule is optional
    //
    //	({@code (...)?}, {@code (...)*},
    //
    // or a block with an empty alternative), then the expected set includes what follows
    // the sub-rule.
    //
    // During loop iteration, it consumes until it sees a token that can start a
    // sub-rule or what follows loop. Yes, that is pretty aggressive. We opt to
    // stay in the loop as long as possible.
    //
    // # Origins
    //
    // Previous versions of ANTLR did a poor job of their recovery within loops.
    // A single mismatch token or missing token would force the parser to bail
    // out of the entire rules surrounding the loop. So, for rule:
    //
    //	classfunc : 'class' ID '{' member* '}'
    //
    // input with an extra token between members would force the parser to
    // consume until it found the next class definition rather than the next
    // member definition of the current class.
    //
    // This functionality cost a bit of effort because the parser has to
    // compare the token set at the start of the loop and at each iteration. If for
    // some reason speed is suffering for you, you can turn off this
    // functionality by simply overriding this method as empty:
    //
    //	{ }
    //
    // [Jim Idle]: https://github.com/jimidle
    public function sync(Parser recognizer) {
        // If already recovering, don't try to Sync
        if self.inErrorRecoveryMode(recognizer) {
            return;
        }

        ATNState s = <ATNState>(<ATN>(<IATNSimulator>recognizer.getInterpreter()).ATN()).states[recognizer.getState()];
        int la = (<TokenStream>recognizer.getTokenStream()).LA(1);

        // try cheaper subset first might get lucky. seems to shave a wee bit off
        IntervalSet nextTokens = (<ATN>recognizer.getATN()).nextTokens(s, ());
        // K16: Java tests LA(1) first and forgets a saved context, then, where the next
        // tokens include epsilon, saves the first context and state it sees. Go:
        // if nextTokens.contains(TokenEpsilon) || nextTokens.contains(la) {
        // 	return
        // }
        if nextTokens.contains(la) {
            self.nextTokensContext = ();
            self.nextTokensState = ATNStateInvalidStateNumber;
            return;
        }
        if nextTokens.contains(TokenEpsilon) {
            if self.nextTokensContext is () {
                self.nextTokensContext = recognizer.getParserRuleContext();
                self.nextTokensState = recognizer.getState();
            }
            return;
        }

        match s.getStateType() {
            ATNStateBlockStart|ATNStateStarBlockStart|ATNStatePlusBlockStart|ATNStateStarLoopEntry => {
                // Report error and recover if possible
                if self.singleTokenDeletion(recognizer) !is () {
                    return;
                }
                recognizer.setError(newInputMisMatchException(recognizer));
            }
            ATNStatePlusLoopBack|ATNStateStarLoopBack => {
                self.reportUnwantedToken(recognizer);
                IntervalSet expecting = newIntervalSet();
                _ = expecting.addSet(recognizer.getExpectedTokens());
                IntervalSet whatFollowsLoopIterationOrRule = expecting.addSet(self.getErrorRecoverySet(recognizer));
                self.consumeUntil(recognizer, whatFollowsLoopIterationOrRule);
            }
            _ => {
                // do nothing if we can't identify the exact kind of ATN state
            }
        }
    }

    // ReportNoViableAlternative is called by [ReportError] when the exception is a [NoViableAltException].
    //
    // See also [ReportError]
    public function reportNoViableAlternative(Parser recognizer, NoViableAltException e) {
        TokenStream? tokens = recognizer.getTokenStream();
        string input;
        if tokens !is () {
            if (<Token>e.startToken).getTokenType() == TokenEOF {
                input = "<EOF>";
            } else {
                input = tokens.getTextFromTokens(e.startToken, e.getOffendingToken());
            }
        } else {
            input = "<unknown input>";
        }
        string msg = "no viable alternative at input " + self.escapeWSAndQuote(input);
        recognizer.notifyErrorListeners(msg, e.getOffendingToken(), e);
    }

    // ReportInputMisMatch is called by [ReportError] when the exception is an [InputMisMatchException]
    //
    // See also: [ReportError]
    public function reportInputMisMatch(Parser recognizer, InputMisMatchException e) {
        string msg = "mismatched input " + self.getTokenErrorDisplay(e.getOffendingToken()) +
            " expecting " + (<IntervalSet>e.getExpectedTokens()).stringVerbose(recognizer.getLiteralNames(), recognizer.getSymbolicNames(), false);
        recognizer.notifyErrorListeners(msg, e.getOffendingToken(), e);
    }

    // ReportFailedPredicate is called by [ReportError] when the exception is a [FailedPredicateException].
    //
    // See also: [ReportError]
    public function reportFailedPredicate(Parser recognizer, FailedPredicateException e) {
        string ruleName = (<string[]>recognizer.getRuleNames())[(<ParserRuleContext>recognizer.getParserRuleContext()).getRuleIndex()];
        string msg = "rule " + ruleName + " " + e.base.message;
        recognizer.notifyErrorListeners(msg, e.getOffendingToken(), e);
    }

    // ReportUnwantedToken is called to report a syntax error that requires the removal
    // of a token from the input stream. At the time d method is called, the
    // erroneous symbol is the current LT(1) symbol and has not yet been
    // removed from the input stream. When this method returns,
    // recognizer is in error recovery mode.
    //
    // This method is called when singleTokenDeletion identifies
    // single-token deletion as a viable recovery strategy for a mismatched
    // input error.
    //
    // The default implementation simply returns if the handler is already in
    // error recovery mode. Otherwise, it calls beginErrorCondition to
    // enter error recovery mode, followed by calling
    // [NotifyErrorListeners]
    public function reportUnwantedToken(Parser recognizer) {
        if self.inErrorRecoveryMode(recognizer) {
            return;
        }
        self.beginErrorCondition(recognizer);
        Token? t = recognizer.getCurrentToken();
        string tokenName = self.getTokenErrorDisplay(t);
        IntervalSet expecting = self.getExpectedTokens(recognizer);
        string msg = "extraneous input " + tokenName + " expecting " +
            expecting.stringVerbose(recognizer.getLiteralNames(), recognizer.getSymbolicNames(), false);
        recognizer.notifyErrorListeners(msg, t, ());
    }

    // ReportMissingToken is called to report a syntax error which requires the
    // insertion of a missing token into the input stream. At the time this
    // method is called, the missing token has not yet been inserted. When this
    // method returns, recognizer is in error recovery mode.
    //
    // This method is called when singleTokenInsertion identifies
    // single-token insertion as a viable recovery strategy for a mismatched
    // input error.
    //
    // The default implementation simply returns if the handler is already in
    // error recovery mode. Otherwise, it calls beginErrorCondition to
    // enter error recovery mode, followed by calling [NotifyErrorListeners]
    public function reportMissingToken(Parser recognizer) {
        if self.inErrorRecoveryMode(recognizer) {
            return;
        }
        self.beginErrorCondition(recognizer);
        Token? t = recognizer.getCurrentToken();
        IntervalSet expecting = self.getExpectedTokens(recognizer);
        string msg = "missing " + expecting.stringVerbose(recognizer.getLiteralNames(), recognizer.getSymbolicNames(), false) +
            " at " + self.getTokenErrorDisplay(t);
        recognizer.notifyErrorListeners(msg, t, ());
    }

    // The RecoverInline default implementation attempts to recover from the mismatched input
    // by using single token insertion and deletion as described below. If the
    // recovery attempt fails, this method panics with [InputMisMatchException}.
    // TODO: Not sure that panic() is the right thing to do here - JI
    //
    // # EXTRA TOKEN (single token deletion)
    //
    // LA(1) is not what we are looking for. If LA(2) has the
    // right token, however, then assume LA(1) is some extra spurious
    // token and delete it. Then consume and return the next token (which was
    // the LA(2) token) as the successful result of the Match operation.
    //
    // # This recovery strategy is implemented by singleTokenDeletion
    //
    // # MISSING TOKEN (single token insertion)
    //
    // If current token  -at LA(1) - is consistent with what could come
    // after the expected LA(1) token, then assume the token is missing
    // and use the parser's [TokenFactory] to create it on the fly. The
    // “insertion” is performed by returning the created token as the successful
    // result of the Match operation.
    //
    // This recovery strategy is implemented by [SingleTokenInsertion].
    //
    // # Example
    //
    // For example, Input i=(3 is clearly missing the ')'. When
    // the parser returns from the nested call to expr, it will have
    // call the chain:
    //
    //	stat → expr → atom
    //
    // and it will be trying to Match the ')' at this point in the
    // derivation:
    //
    //	  : ID '=' '(' INT ')' ('+' atom)* ';'
    //		                ^
    //
    // The attempt to [Match] ')' will fail when it sees ';' and
    // call [RecoverInline]. To recover, it sees that LA(1)==';'
    // is in the set of tokens that can follow the ')' token reference
    // in rule atom. It can assume that you forgot the ')'.
    public function recoverInline(Parser recognizer) returns Token? {
        // SINGLE TOKEN DELETION
        Token? MatchedSymbol = self.singleTokenDeletion(recognizer);
        if MatchedSymbol !is () {
            // we have deleted the extra token.
            // now, move past ttype token as if all were ok
            _ = recognizer.consume();
            return MatchedSymbol;
        }
        // SINGLE TOKEN INSERTION
        if self.singleTokenInsertion(recognizer) {
            return self.getMissingSymbol(recognizer);
        }
        // even that didn't work must panic the exception
        // K16: Java builds the exception with the context and state that sync saved, when
        // it saved one. Go: recognizer.SetError(NewInputMisMatchException(recognizer))
        ParserRuleContext? nextTokensContext = self.nextTokensContext;
        if nextTokensContext is () {
            recognizer.setError(newInputMisMatchException(recognizer));
        } else {
            recognizer.setError(newInputMisMatchExceptionWithState(recognizer, self.nextTokensState, nextTokensContext));
        }
        return ();
    }

    // SingleTokenInsertion implements the single-token insertion inline error recovery
    // strategy. It is called by [RecoverInline] if the single-token
    // deletion strategy fails to recover from the mismatched input. If this
    // method returns {@code true}, {@code recognizer} will be in error recovery
    // mode.
    //
    // This method determines whether single-token insertion is viable by
    // checking if the LA(1) input symbol could be successfully Matched
    // if it were instead the LA(2) symbol. If this method returns
    // {@code true}, the caller is responsible for creating and inserting a
    // token with the correct type to produce this behavior.</p>
    //
    // This func returns true if single-token insertion is a viable recovery
    // strategy for the current mismatched input.
    public function singleTokenInsertion(Parser recognizer) returns boolean {
        int currentSymbolType = (<TokenStream>recognizer.getTokenStream()).LA(1);
        // if current token is consistent with what could come after current
        // ATN state, then we know we're missing a token error recovery
        // is free to conjure up and insert the missing token
        ATN atn = <ATN>(<IATNSimulator>recognizer.getInterpreter()).ATN();
        ATNState currentState = <ATNState>atn.states[recognizer.getState()];
        ATNState next = <ATNState>currentState.getTransitions()[0].getTarget();
        IntervalSet expectingAtLL2 = atn.nextTokens(next, recognizer.getParserRuleContext());
        if expectingAtLL2.contains(currentSymbolType) {
            self.reportMissingToken(recognizer);
            return true;
        }

        return false;
    }

    // SingleTokenDeletion implements the single-token deletion inline error recovery
    // strategy. It is called by [RecoverInline] to attempt to recover
    // from mismatched input. If this method returns nil, the parser and error
    // handler state will not have changed. If this method returns non-nil,
    // recognizer will not be in error recovery mode since the
    // returned token was a successful Match.
    //
    // If the single-token deletion is successful, this method calls
    // [ReportUnwantedToken] to Report the error, followed by
    // [Consume] to actually “delete” the extraneous token. Then,
    // before returning, [ReportMatch] is called to signal a successful
    // Match.
    //
    // The func returns the successfully Matched [Token] instance if single-token
    // deletion successfully recovers from the mismatched input, otherwise nil.
    public function singleTokenDeletion(Parser recognizer) returns Token? {
        int NextTokenType = (<TokenStream>recognizer.getTokenStream()).LA(2);
        IntervalSet expecting = self.getExpectedTokens(recognizer);
        if expecting.contains(NextTokenType) {
            self.reportUnwantedToken(recognizer);
            // print("recoverFromMisMatchedToken deleting " \
            // + str(recognizer.GetTokenStream().LT(1)) \
            // + " since " + str(recognizer.GetTokenStream().LT(2)) \
            // + " is what we want", file=sys.stderr)
            _ = recognizer.consume(); // simply delete extra token
            // we want to return the token we're actually Matching
            Token? MatchedSymbol = recognizer.getCurrentToken();
            self.reportMatch(recognizer); // we know current token is correct
            return MatchedSymbol;
        }

        return ();
    }

    // GetMissingSymbol conjures up a missing token during error recovery.
    //
    // The recognizer attempts to recover from single missing
    // symbols. But, actions might refer to that missing symbol.
    // For example:
    //
    //	x=ID {f($x)}.
    //
    // The action clearly assumes
    // that there has been an identifier Matched previously and that
    // $x points at that token. If that token is missing, but
    // the next token in the stream is what we want we assume that
    // this token is missing, and we keep going. Because we
    // have to return some token to replace the missing token,
    // we have to conjure one up. This method gives the user control
    // over the tokens returned for missing tokens. Mostly,
    // you will want to create something special for identifier
    // tokens. For literals such as '{' and ',', the default
    // action in the parser or tree parser works. It simply creates
    // a [CommonToken] of the appropriate type. The text will be the token name.
    // If you need to change which tokens must be created by the lexer,
    // override this method to create the appropriate tokens.
    public function getMissingSymbol(Parser recognizer) returns Token {
        Token currentSymbol = <Token>recognizer.getCurrentToken();
        IntervalSet expecting = self.getExpectedTokens(recognizer);
        int expectedTokenType = expecting.first();
        string tokenText;

        if expectedTokenType == TokenEOF {
            tokenText = "<missing EOF>";
        } else {
            // K8: Java's getVocabulary().getDisplayName(expectedTokenType): the literal
            // name, then the symbolic name, then the number, which elementName gives for
            // every type but EOF and epsilon (the expected tokens never hold epsilon). Go:
            // ln := recognizer.GetLiteralNames()
            // if expectedTokenType > 0 && expectedTokenType < len(ln) {
            // 	tokenText = "<missing " + recognizer.GetLiteralNames()[expectedTokenType] + ">"
            // } else {
            // 	tokenText = "<missing undefined>" // TODO: matches the JS impl
            // }
            tokenText = "<missing " + expecting.elementName(recognizer.getLiteralNames(), recognizer.getSymbolicNames(), expectedTokenType) + ">";
        }
        Token current = currentSymbol;
        Token? lookback = (<TokenStream>recognizer.getTokenStream()).LT(-1);
        if current.getTokenType() == TokenEOF && lookback !is () {
            current = lookback;
        }

        TokenFactory tf = recognizer.getTokenFactory();

        return tf.create(current.getSource(), expectedTokenType, tokenText, TokenDefaultChannel, -1, -1, current.getLine(), current.getColumn());
    }

    public function getExpectedTokens(Parser recognizer) returns IntervalSet {
        return recognizer.getExpectedTokens();
    }

    // GetTokenErrorDisplay determines how  a token should be displayed in an error message.
    // The default is to display just the text, but during development you might
    // want to have a lot of information spit out. Override this func in that case
    // to use t.String() (which, for [CommonToken], dumps everything about
    // the token). This is better than forcing you to override a method in
    // your token objects because you don't have to go modify your lexer
    // so that it creates a new type.
    public function getTokenErrorDisplay(Token? t) returns string {
        if t is () {
            return "<no token>";
        }
        string s = t.getText();
        if s == "" {
            if t.getTokenType() == TokenEOF {
                s = "<EOF>";
            } else {
                s = "<" + t.getTokenType().toString() + ">";
            }
        }
        return self.escapeWSAndQuote(s);
    }

    function escapeWSAndQuote(string s0) returns string {
        string s = s0;
        s = replaceAll(s, "\t", "\\t");
        s = replaceAll(s, "\n", "\\n");
        s = replaceAll(s, "\r", "\\r");
        return "'" + s + "'";
    }

    // GetErrorRecoverySet computes the error recovery set for the current rule. During
    // rule invocation, the parser pushes the set of tokens that can
    // follow that rule reference on the stack. This amounts to
    // computing FIRST of what follows the rule reference in the
    // enclosing rule. See LinearApproximator.FIRST().
    //
    // This local follow set only includes tokens
    // from within the rule i.e., the FIRST computation done by
    // ANTLR stops at the end of a rule.
    //
    // # Example
    //
    // When you find a "no viable alt exception", the input is not
    // consistent with any of the alternatives for rule r. The best
    // thing to do is to consume tokens until you see something that
    // can legally follow a call to r or any rule that called r.
    // You don't want the exact set of viable next tokens because the
    // input might just be missing a token--you might consume the
    // rest of the input looking for one of the missing tokens.
    //
    // Consider the grammar:
    //
    //		a : '[' b ']'
    //		  | '(' b ')'
    //		  ;
    //
    //		b : c '^' INT
    //	      ;
    //
    //		c : ID
    //		  | INT
    //		  ;
    //
    // At each rule invocation, the set of tokens that could follow
    // that rule is pushed on a stack. Here are the various
    // context-sensitive follow sets:
    //
    //	FOLLOW(b1_in_a) = FIRST(']') = ']'
    //	FOLLOW(b2_in_a) = FIRST(')') = ')'
    //	FOLLOW(c_in_b)  = FIRST('^') = '^'
    //
    // Upon erroneous input “[]”, the call chain is
    //
    //	a → b → c
    //
    // and, hence, the follow context stack is:
    //
    //	Depth Follow set   Start of rule execution
    //	  0   <EOF>        a (from main())
    //	  1   ']'          b
    //	  2   '^'          c
    //
    // Notice that ')' is not included, because b would have to have
    // been called from a different context in rule a for ')' to be
    // included.
    //
    // For error recovery, we cannot consider FOLLOW(c)
    // (context-sensitive or otherwise). We need the combined set of
    // all context-sensitive FOLLOW sets - the set of all tokens that
    // could follow any reference in the call chain. We need to
    // reSync to one of those tokens. Note that FOLLOW(c)='^' and if
    // we reSync'd to that token, we'd consume until EOF. We need to
    // Sync to context-sensitive FOLLOWs for a, b, and c:
    //
    //	{']','^'}
    //
    // In this case, for input "[]", LA(1) is ']' and in the set, so we would
    // not consume anything. After printing an error, rule c would
    // return normally. Rule b would not find the required '^' though.
    // At this point, it gets a mismatched token error and panics an
    // exception (since LA(1) is not in the viable following token
    // set). The rule exception handler tries to recover, but finds
    // the same recovery set and doesn't consume anything. Rule b
    // exits normally returning to rule a. Now it finds the ']' (and
    // with the successful Match exits errorRecovery mode).
    //
    // So, you can see that the parser walks up the call chain looking
    // for the token that was a member of the recovery set.
    //
    // Errors are not generated in errorRecovery mode.
    //
    // ANTLR's error recovery mechanism is based upon original ideas:
    //
    // [Algorithms + Data Structures = Programs] by Niklaus Wirth and
    // [A note on error recovery in recursive descent parsers].
    //
    // Later, Josef Grosch had some good ideas in [Efficient and Comfortable Error Recovery in Recursive Descent
    // Parsers]
    //
    // Like Grosch I implement context-sensitive FOLLOW sets that are combined  at run-time upon error to avoid overhead
    // during parsing. Later, the runtime Sync was improved for loops/sub-rules see [Sync] docs
    //
    // [A note on error recovery in recursive descent parsers]: http://portal.acm.org/citation.cfm?id=947902.947905
    // [Algorithms + Data Structures = Programs]: https://t.ly/5QzgE
    // [Efficient and Comfortable Error Recovery in Recursive Descent Parsers]: ftp://www.cocolab.com/products/cocktail/doca4.ps/ell.ps.zip
    public function getErrorRecoverySet(Parser recognizer) returns IntervalSet {
        ATN atn = <ATN>(<IATNSimulator>recognizer.getInterpreter()).ATN();
        ParserRuleContext? ctx = recognizer.getParserRuleContext();
        IntervalSet recoverSet = newIntervalSet();
        while ctx !is () && ctx.getInvokingState() >= 0 {
            // compute what follows who invoked us
            ATNState invokingState = <ATNState>atn.states[ctx.getInvokingState()];
            Transition rt = invokingState.getTransitions()[0];
            IntervalSet follow = atn.nextTokens(<ATNState>(<RuleTransition>rt).followState, ());
            _ = recoverSet.addSet(follow);
            // K53: a context without a parent ends the walk, as Java's ctx.parent does; Go's
            // type assertion on the nil parent panicked.
            ctx = <ParserRuleContext?>ctx.getParent();
        }
        recoverSet.removeOne(TokenEpsilon);
        return recoverSet;
    }

    // Consume tokens until one Matches the given token set.//
    function consumeUntil(Parser recognizer, IntervalSet set) {
        int ttype = (<TokenStream>recognizer.getTokenStream()).LA(1);
        while ttype != TokenEOF && !set.contains(ttype) {
            _ = recognizer.consume();
            ttype = (<TokenStream>recognizer.getTokenStream()).LA(1);
        }
    }
}

public function newDefaultErrorStrategy() returns DefaultErrorStrategy {

    DefaultErrorStrategy d = new;

    // Indicates whether the error strategy is currently "recovering from an
    // error". This is used to suppress Reporting multiple error messages while
    // attempting to recover from a detected syntax error.
    //
    // @see //InErrorRecoveryMode
    //
    d.errorRecoveryMode = false;

    // The index into the input stream where the last error occurred.
    // This is used to prevent infinite loops where an error is found
    // but no token is consumed during recovery...another error is found,
    // ad nauseam. This is a failsafe mechanism to guarantee that at least
    // one token/tree node is consumed for two errors.
    //
    d.lastErrorIndex = -1;
    d.lastErrorStates = ();
    return d;
}

// The BailErrorStrategy implementation of ANTLRErrorStrategy responds to syntax errors
// by immediately canceling the parse operation with a
// [ParseCancellationException]. The implementation ensures that the
// [ParserRuleContext//exception] field is set for all parse tree nodes
// that were not completed prior to encountering the error.
//
// This error strategy is useful in the following scenarios.
//
//   - Two-stage parsing: This error strategy allows the first
//     stage of two-stage parsing to immediately terminate if an error is
//     encountered, and immediately fall back to the second stage. In addition to
//     avoiding wasted work by attempting to recover from errors here, the empty
//     implementation of [BailErrorStrategy.Sync] improves the performance of
//     the first stage.
//
//   - Silent validation: When syntax errors are not being
//     Reported or logged, and the parse result is simply ignored if errors occur,
//     the [BailErrorStrategy] avoids wasting work on recovering from errors
//     when the result will be ignored either way.
//
//     myparser.SetErrorHandler(NewBailErrorStrategy())
//
// See also: [Parser.SetErrorHandler(ANTLRErrorStrategy)]
public class BailErrorStrategy {
    *ErrorStrategy;
    // var _ ErrorStrategy = &BailErrorStrategy{}

    DefaultErrorStrategy base = new;

    // Recover Instead of recovering from exception e, re-panic it wrapped
    // in a [ParseCancellationException] so it is not caught by the
    // rule func catches. Use Exception.GetCause() to get the
    // original [RecognitionException].
    public function recover(Parser recognizer, RecognitionException e) {
        ParserRuleContext? context = recognizer.getParserRuleContext();
        while context !is () {
            context.setException(e);
            Tree? parent = context.getParent();
            if parent is ParserRuleContext {
                context = parent;
            } else {
                context = ();
            }
        }
        // K3: the exception carries e as its cause, as Java's ParseCancellationException(e)
        // does; Go left a TODO. Go:
        // recognizer.SetError(NewParseCancellationException()) // TODO: we don't emit e properly
        recognizer.setError(newParseCancellationExceptionWithCause(e));
    }

    // RecoverInline makes sure we don't attempt to recover inline if the parser
    // successfully recovers, it won't panic an exception.
    public function recoverInline(Parser recognizer) returns Token? {
        self.recover(recognizer, newInputMisMatchException(recognizer));

        return ();
    }

    // Sync makes sure we don't attempt to recover from problems in sub-rules.
    public function sync(Parser _p1) {
    }

    // The methods promoted from the embedded *DefaultErrorStrategy (section 3.2).
    public function reset(Parser recognizer) => self.base.reset(recognizer);
    function beginErrorCondition(Parser recognizer) => self.base.beginErrorCondition(recognizer);
    public function inErrorRecoveryMode(Parser recognizer) returns boolean => self.base.inErrorRecoveryMode(recognizer);
    function endErrorCondition(Parser recognizer) => self.base.endErrorCondition(recognizer);
    public function reportMatch(Parser recognizer) => self.base.reportMatch(recognizer);
    public function reportError(Parser recognizer, RecognitionException e) => self.base.reportError(recognizer, e);
    public function reportNoViableAlternative(Parser recognizer, NoViableAltException e) => self.base.reportNoViableAlternative(recognizer, e);
    public function reportInputMisMatch(Parser recognizer, InputMisMatchException e) => self.base.reportInputMisMatch(recognizer, e);
    public function reportFailedPredicate(Parser recognizer, FailedPredicateException e) => self.base.reportFailedPredicate(recognizer, e);
    public function reportUnwantedToken(Parser recognizer) => self.base.reportUnwantedToken(recognizer);
    public function reportMissingToken(Parser recognizer) => self.base.reportMissingToken(recognizer);
    public function singleTokenInsertion(Parser recognizer) returns boolean => self.base.singleTokenInsertion(recognizer);
    public function singleTokenDeletion(Parser recognizer) returns Token? => self.base.singleTokenDeletion(recognizer);
    public function getMissingSymbol(Parser recognizer) returns Token => self.base.getMissingSymbol(recognizer);
    public function getExpectedTokens(Parser recognizer) returns IntervalSet => self.base.getExpectedTokens(recognizer);
    public function getTokenErrorDisplay(Token? t) returns string => self.base.getTokenErrorDisplay(t);
    function escapeWSAndQuote(string s) returns string => self.base.escapeWSAndQuote(s);
    public function getErrorRecoverySet(Parser recognizer) returns IntervalSet => self.base.getErrorRecoverySet(recognizer);
    function consumeUntil(Parser recognizer, IntervalSet set) => self.base.consumeUntil(recognizer, set);
}

//goland:noinspection GoUnusedExportedFunction
public function newBailErrorStrategy() returns BailErrorStrategy {

    BailErrorStrategy b = new;

    b.base = newDefaultErrorStrategy();

    return b;
}
