// Copyright (c) 2012-2022 The ANTLR Project. All rights reserved.
// Use of this file is governed by the BSD 3-clause license that
// can be found in the LICENSE.txt file in the project root.

import ballerina/io;

// Provides an empty default implementation of {@link ANTLRErrorListener}. The
// default implementation of each method does nothing, but can be overridden as
// necessary.

public type ErrorListener object {
    public function syntaxError(Recognizer recognizer, any offendingSymbol, int line, int column, string msg, RecognitionException? e);
    public function reportAmbiguity(Parser recognizer, DFA dfa, int startIndex, int stopIndex, boolean exact, BitSet? ambigAlts, ATNConfigSet configs);
    public function reportAttemptingFullContext(Parser recognizer, DFA dfa, int startIndex, int stopIndex, BitSet? conflictingAlts, ATNConfigSet configs);
    public function reportContextSensitivity(Parser recognizer, DFA dfa, int startIndex, int stopIndex, int prediction, ATNConfigSet configs);
};

public class DefaultErrorListener {
    *ErrorListener;

    public function syntaxError(Recognizer _p1, any _p2, int _p3, int _p4, string _p5, RecognitionException? _p6) {
    }

    public function reportAmbiguity(Parser _p1, DFA _p2, int _p3, int _p4, boolean _p5, BitSet? _p6, ATNConfigSet _p7) {
    }

    public function reportAttemptingFullContext(Parser _p1, DFA _p2, int _p3, int _p4, BitSet? _p5, ATNConfigSet _p6) {
    }

    public function reportContextSensitivity(Parser _p1, DFA _p2, int _p3, int _p4, int _p5, ATNConfigSet _p6) {
    }
}

//goland:noinspection GoUnusedExportedFunction
public function newDefaultErrorListener() returns DefaultErrorListener {
    return new;
}

public class ConsoleErrorListener {
    *ErrorListener;
    DefaultErrorListener base = new;

    // SyntaxError prints messages to System.err containing the
    // values of line, charPositionInLine, and msg using
    // the following format:
    //
    //	line <line>:<charPositionInLine> <msg>
    public function syntaxError(Recognizer _p1, any _p2, int line, int column, string msg, RecognitionException? _p6) {
        io:fprintln(io:stderr, "line " + line.toString() + ":" + column.toString() + " " + msg);
    }

    public function reportAmbiguity(Parser recognizer, DFA dfa, int startIndex, int stopIndex, boolean exact, BitSet? ambigAlts, ATNConfigSet configs)
        => self.base.reportAmbiguity(recognizer, dfa, startIndex, stopIndex, exact, ambigAlts, configs);

    public function reportAttemptingFullContext(Parser recognizer, DFA dfa, int startIndex, int stopIndex, BitSet? conflictingAlts, ATNConfigSet configs)
        => self.base.reportAttemptingFullContext(recognizer, dfa, startIndex, stopIndex, conflictingAlts, configs);

    public function reportContextSensitivity(Parser recognizer, DFA dfa, int startIndex, int stopIndex, int prediction, ATNConfigSet configs)
        => self.base.reportContextSensitivity(recognizer, dfa, startIndex, stopIndex, prediction, configs);
}

public function newConsoleErrorListener() returns ConsoleErrorListener {
    return new;
}

// ConsoleErrorListenerINSTANCE provides a default instance of {@link ConsoleErrorListener}.
public ConsoleErrorListener ConsoleErrorListenerINSTANCE = newConsoleErrorListener();

public class ProxyErrorListener {
    *ErrorListener;
    DefaultErrorListener base = new;
    ErrorListener[] delegates = [];

    public function syntaxError(Recognizer recognizer, any offendingSymbol, int line, int column, string msg, RecognitionException? e) {
        foreach ErrorListener d in self.delegates {
            d.syntaxError(recognizer, offendingSymbol, line, column, msg, e);
        }
    }

    public function reportAmbiguity(Parser recognizer, DFA dfa, int startIndex, int stopIndex, boolean exact, BitSet? ambigAlts, ATNConfigSet configs) {
        foreach ErrorListener d in self.delegates {
            d.reportAmbiguity(recognizer, dfa, startIndex, stopIndex, exact, ambigAlts, configs);
        }
    }

    public function reportAttemptingFullContext(Parser recognizer, DFA dfa, int startIndex, int stopIndex, BitSet? conflictingAlts, ATNConfigSet configs) {
        foreach ErrorListener d in self.delegates {
            d.reportAttemptingFullContext(recognizer, dfa, startIndex, stopIndex, conflictingAlts, configs);
        }
    }

    public function reportContextSensitivity(Parser recognizer, DFA dfa, int startIndex, int stopIndex, int prediction, ATNConfigSet configs) {
        foreach ErrorListener d in self.delegates {
            d.reportContextSensitivity(recognizer, dfa, startIndex, stopIndex, prediction, configs);
        }
    }
}

public function newProxyErrorListener(ErrorListener[]? delegates) returns ProxyErrorListener {
    if delegates is () {
        // K82: Go panicked with "delegates is not provided"
        panic error("delegates");
    }
    ProxyErrorListener l = new;
    l.delegates = delegates;
    return l;
}
