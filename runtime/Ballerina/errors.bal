// Copyright (c) 2012-2022 The ANTLR Project. All rights reserved.
// Use of this file is governed by the BSD 3-clause license that
// can be found in the LICENSE.txt file in the project root.

// The root of the ANTLR exception hierarchy. In general, ANTLR tracks just
//  3 kinds of errors: prediction errors, failed predicate errors, and
//  mismatched input errors. In each case, the parser knows where it is
//  in the input, where it is in the ATN, the rule invocation stack,
//  and what kind of problem occurred.

public type RecognitionException object {
    public function getOffendingToken() returns Token?;
    public function getMessage() returns string;
    public function getInputStream() returns IntStream?;
};

public class BaseRecognitionException {
    *RecognitionException;

    string message = "";
    Recognizer? recognizer = ();
    Token? offendingToken = ();
    int offendingState = 0;
    RuleContext? ctx = ();
    IntStream? input = ();

    public function getMessage() returns string {
        return self.message;
    }

    public function getOffendingToken() returns Token? {
        return self.offendingToken;
    }

    public function getInputStream() returns IntStream? {
        return self.input;
    }

    // <p>If the state number is not known, b method returns -1.</p>

    // getExpectedTokens gets the set of input symbols which could potentially follow the
    // previously Matched symbol at the time this exception was raised.
    //
    // If the set of expected tokens is not known and could not be computed,
    // this method returns nil.
    //
    // The func returns the set of token types that could potentially follow the current
    // state in the {ATN}, or nil if the information is not available.

    function getExpectedTokens() returns IntervalSet? {
        Recognizer? recognizer = self.recognizer;
        if recognizer !is () {
            return (<ATN>recognizer.getATN()).getExpectedTokens(self.offendingState, self.ctx);
        }

        return ();
    }

    public function toString() returns string {
        return self.message;
    }
}

public function newBaseRecognitionException(string message, Recognizer? recognizer, IntStream? input, RuleContext? ctx) returns BaseRecognitionException {

    // todo
    //	Error.call(this)
    //
    //	if (!!Error.captureStackTrace) {
    //        Error.captureStackTrace(this, RecognitionException)
    //	} else {
    //		stack := NewError().stack
    //	}
    // TODO: may be able to use - "runtime" func Stack(buf []byte, all bool) int

    BaseRecognitionException t = new;

    t.message = message;
    t.recognizer = recognizer;
    t.input = input;
    t.ctx = ctx;

    // The current Token when an error occurred. Since not all streams
    // support accessing symbols by index, we have to track the {@link Token}
    // instance itself.
    //
    t.offendingToken = ();

    // Get the ATN state number the parser was in at the time the error
    // occurred. For NoViableAltException and LexerNoViableAltException exceptions, this is the
    // DecisionState number. For others, it is the state whose outgoing edge we couldn't Match.
    //
    t.offendingState = -1;
    Recognizer? tRecognizer = t.recognizer;
    if tRecognizer !is () {
        t.offendingState = tRecognizer.getState();
    }

    return t;
}

public distinct class LexerNoViableAltException {
    *RecognitionException;

    BaseRecognitionException base = new;

    int startIndex = 0;
    ATNConfigSet? deadEndConfigs = ();

    public function getMessage() returns string => self.base.getMessage();
    public function getOffendingToken() returns Token? => self.base.getOffendingToken();
    public function getInputStream() returns IntStream? => self.base.getInputStream();
    function getExpectedTokens() returns IntervalSet? => self.base.getExpectedTokens();

    public function toString() returns string {
        string symbol = "";
        if self.startIndex >= 0 && self.startIndex < (<IntStream>self.base.input).size() {
            symbol = (<CharStream>self.base.input).getTextFromInterval(newInterval(self.startIndex, self.startIndex));
            // K25: Java escapes the symbol
            symbol = escapeWhitespace(symbol, false);
        }
        // K25: Go returned "LexerNoViableAltException" + symbol
        return "LexerNoViableAltException('" + symbol + "')";
    }
}

public function newLexerNoViableAltException(Lexer? lexer, CharStream input, int startIndex, ATNConfigSet? deadEndConfigs) returns LexerNoViableAltException {

    LexerNoViableAltException l = new;

    l.base = newBaseRecognitionException("", lexer, input, ());

    l.startIndex = startIndex;
    l.deadEndConfigs = deadEndConfigs;

    return l;
}

public distinct class NoViableAltException {
    *RecognitionException;

    BaseRecognitionException base = new;

    Token? startToken = ();
    // K14: Go's own offendingToken and ctx fields hid the base exception's, so
    // GetOffendingToken() returned nil; both are left out, and the base's are used.
    ATNConfigSet? deadEndConfigs = ();

    public function getMessage() returns string => self.base.getMessage();
    public function getOffendingToken() returns Token? => self.base.getOffendingToken();
    public function getInputStream() returns IntStream? => self.base.getInputStream();
    function getExpectedTokens() returns IntervalSet? => self.base.getExpectedTokens();
    public function toString() returns string => self.base.toString();
}

// NewNoViableAltException creates an exception indicating that the parser could not decide which of two or more paths
// to take based upon the remaining input. It tracks the starting token
// of the offending input and also knows where the parser was
// in the various paths when the error.
//
// Reported by [ReportNoViableAlternative]
public function newNoViableAltException(Parser recognizer, TokenStream? input0, Token? startToken0, Token? offendingToken0, ATNConfigSet? deadEndConfigs, ParserRuleContext? ctx0) returns NoViableAltException {

    // Go: if ctx == nil { ctx = recognizer.GetParserRuleContext() } (E44)
    ParserRuleContext? ctx = ctx0 is () ? recognizer.getParserRuleContext() : ctx0;

    // Go: if offendingToken == nil { offendingToken = recognizer.GetCurrentToken() }
    Token? offendingToken = offendingToken0 is () ? recognizer.getCurrentToken() : offendingToken0;

    // Go: if startToken == nil { startToken = recognizer.GetCurrentToken() }
    Token? startToken = startToken0 is () ? recognizer.getCurrentToken() : startToken0;

    // Go: if input == nil { input = recognizer.GetInputStream().(TokenStream) }
    TokenStream input = input0 is () ? <TokenStream>recognizer.getInputStream() : input0;

    NoViableAltException n = new;
    n.base = newBaseRecognitionException("", recognizer, input, ctx);

    // Which configurations did we try at input.Index() that couldn't Match
    // input.LT(1)
    n.deadEndConfigs = deadEndConfigs;

    // The token object at the start index the input stream might
    // not be buffering tokens so get a reference to it.
    //
    // At the time the error occurred, of course the stream needs to keep a
    // buffer of all the tokens, but later we might not have access to those.
    n.startToken = startToken;
    // K14: Go set its own offendingToken field
    n.base.offendingToken = offendingToken;

    return n;
}

public distinct class InputMisMatchException {
    *RecognitionException;

    BaseRecognitionException base = new;

    public function getMessage() returns string => self.base.getMessage();
    public function getOffendingToken() returns Token? => self.base.getOffendingToken();
    public function getInputStream() returns IntStream? => self.base.getInputStream();
    function getExpectedTokens() returns IntervalSet? => self.base.getExpectedTokens();
    public function toString() returns string => self.base.toString();
}

// NewInputMisMatchException creates an exception that signifies any kind of mismatched input exceptions such as
// when the current input does not Match the expected token.
public function newInputMisMatchException(Parser recognizer) returns InputMisMatchException {

    InputMisMatchException i = new;
    i.base = newBaseRecognitionException("", recognizer, recognizer.getInputStream(), recognizer.getParserRuleContext());

    i.base.offendingToken = recognizer.getCurrentToken();

    return i;

}

// K16: Java's InputMismatchException(Parser, int, ParserRuleContext), which
// DefaultErrorStrategy.recoverInline uses for the context saved by sync; Go has no
// counterpart.
public function newInputMisMatchExceptionWithState(Parser recognizer, int state, ParserRuleContext? ctx) returns InputMisMatchException {

    InputMisMatchException i = new;
    i.base = newBaseRecognitionException("", recognizer, recognizer.getInputStream(), ctx);

    i.base.offendingState = state;
    i.base.offendingToken = recognizer.getCurrentToken();

    return i;

}

// FailedPredicateException indicates that a semantic predicate failed during validation. Validation of predicates
// occurs when normally parsing the alternative just like Matching a token.
// Disambiguating predicate evaluation occurs when we test a predicate during
// prediction.
public distinct class FailedPredicateException {
    *RecognitionException;

    BaseRecognitionException base = new;

    int ruleIndex = 0;
    int predicateIndex = 0;
    string predicate = "";

    public function getMessage() returns string => self.base.getMessage();
    public function getOffendingToken() returns Token? => self.base.getOffendingToken();
    public function getInputStream() returns IntStream? => self.base.getInputStream();
    function getExpectedTokens() returns IntervalSet? => self.base.getExpectedTokens();
    public function toString() returns string => self.base.toString();

    function formatMessage(string predicate, string message) returns string {
        if message != "" {
            return message;
        }

        return "failed predicate: {" + predicate + "}?";
    }
}

//goland:noinspection GoUnusedExportedFunction
public function newFailedPredicateException(Parser recognizer, string predicate, string message) returns FailedPredicateException {

    FailedPredicateException f = new;

    f.base = newBaseRecognitionException(f.formatMessage(predicate, message), recognizer, recognizer.getInputStream(), recognizer.getParserRuleContext());

    // Go reads the simulator's atn field; the interface gives it through ATN() (E40)
    ATN atn = <ATN>(<IATNSimulator>recognizer.getInterpreter()).ATN();
    ATNState s = <ATNState>atn.states[recognizer.getState()];
    Transition trans = s.getTransitions()[0];
    if trans is PredicateTransition {
        PredicateTransition trans2 = trans;
        f.ruleIndex = trans2.ruleIndex;
        f.predicateIndex = trans2.predIndex;
    } else {
        f.ruleIndex = 0;
        f.predicateIndex = 0;
    }
    f.predicate = predicate;
    f.base.offendingToken = recognizer.getCurrentToken();

    return f;
}

public distinct class ParseCancellationException {
    *RecognitionException;

    // K3: Java's cause (ParseCancellationException(Throwable cause)), the exception that
    // BailErrorStrategy gave up on; Go dropped it (D214).
    RecognitionException? cause = ();

    // getCause returns the exception that BailErrorStrategy gave up on, Java's getCause().
    public function getCause() returns RecognitionException? {
        return self.cause;
    }

    public function getOffendingToken() returns Token? {
        //TODO implement me
        panic error("implement me");
    }

    public function getMessage() returns string {
        //TODO implement me
        // K3: Go panicked "implement me"; Java's getMessage() returns null here, and ""
        // stands for null (K85)
        return "";
    }

    public function getInputStream() returns IntStream? {
        //TODO implement me
        panic error("implement me");
    }
}

public function newParseCancellationException() returns ParseCancellationException {
    //	Error.call(this)
    //	Error.captureStackTrace(this, ParseCancellationException)
    return new;
}

// newParseCancellationExceptionWithCause is Java's ParseCancellationException(Throwable
// cause), which BailErrorStrategy uses (K3, D214).
public function newParseCancellationExceptionWithCause(RecognitionException cause) returns ParseCancellationException {
    ParseCancellationException p = newParseCancellationException();
    p.cause = cause;
    return p;
}

// ParseCancellationError is the sentinel error that unwinds the rule functions of a
// generated parser when BailErrorStrategy gives up, as Java's ParseCancellationException
// unwinds past every rule's catch of RecognitionException (Q3a, K3). An error can't hold
// the exception (E3a): the parser holds it, through getError(), with its cause (D214).
public type ParseCancellationError distinct error;
