// Copyright (c) 2012-2022 The ANTLR Project. All rights reserved.
// Use of this file is governed by the BSD 3-clause license that
// can be found in the LICENSE.txt file in the project root.

//
// This implementation of {@link ANTLRErrorListener} can be used to identify
// certain potential correctness and performance problems in grammars. "reports"
// are made by calling {@link Parser//NotifyErrorListeners} with the appropriate
// message.
//
// <ul>
// <li><b>Ambiguities</b>: These are cases where more than one path through the
// grammar can Match the input.</li>
// <li><b>Weak context sensitivity</b>: These are cases where full-context
// prediction resolved an SLL conflict to a unique alternative which equaled the
// minimum alternative of the SLL conflict.</li>
// <li><b>Strong (forced) context sensitivity</b>: These are cases where the
// full-context prediction resolved an SLL conflict to a unique alternative,
// <em>and</em> the minimum alternative of the SLL conflict was found to not be
// a truly viable alternative. Two-stage parsing cannot be used for inputs where
// d situation occurs.</li>
// </ul>

public class DiagnosticErrorListener {
    *ErrorListener;
    DefaultErrorListener base = new;

    boolean exactOnly = false;

    public function syntaxError(Recognizer recognizer, any offendingSymbol, int line, int column, string msg, RecognitionException? e)
        => self.base.syntaxError(recognizer, offendingSymbol, line, column, msg, e);

    public function reportAmbiguity(Parser recognizer, DFA dfa, int startIndex, int stopIndex, boolean exact, BitSet? ambigAlts, ATNConfigSet configs) {
        if self.exactOnly && !exact {
            return;
        }
        string msg = "reportAmbiguity d=" +
            self.getDecisionDescription(recognizer, dfa) +
            ": ambigAlts=" +
            self.getConflictingAlts(ambigAlts, configs).toString() +
            ", input='" +
            (<TokenStream>recognizer.getTokenStream()).getTextFromInterval(newInterval(startIndex, stopIndex)) + "'";
        recognizer.notifyErrorListeners(msg, (), ());
    }

    public function reportAttemptingFullContext(Parser recognizer, DFA dfa, int startIndex, int stopIndex, BitSet? _p1, ATNConfigSet _p2) {

        string msg = "reportAttemptingFullContext d=" +
            self.getDecisionDescription(recognizer, dfa) +
            ", input='" +
            (<TokenStream>recognizer.getTokenStream()).getTextFromInterval(newInterval(startIndex, stopIndex)) + "'";
        recognizer.notifyErrorListeners(msg, (), ());
    }

    public function reportContextSensitivity(Parser recognizer, DFA dfa, int startIndex, int stopIndex, int _p1, ATNConfigSet _p2) {
        string msg = "reportContextSensitivity d=" +
            self.getDecisionDescription(recognizer, dfa) +
            ", input='" +
            (<TokenStream>recognizer.getTokenStream()).getTextFromInterval(newInterval(startIndex, stopIndex)) + "'";
        recognizer.notifyErrorListeners(msg, (), ());
    }

    function getDecisionDescription(Parser recognizer, DFA dfa) returns string {
        int decision = dfa.decision;
        int ruleIndex = (<DecisionState>dfa.atnStartState).getRuleIndex();

        string[]? ruleNames = recognizer.getRuleNames();
        int ruleNamesLength = ruleNames is () ? 0 : ruleNames.length();
        if ruleIndex < 0 || ruleIndex >= ruleNamesLength {
            return decision.toString();
        }
        string ruleName = (<string[]>ruleNames)[ruleIndex];
        if ruleName == "" {
            return decision.toString();
        }
        return decision.toString() + " (" + ruleName + ")";
    }

    // Computes the set of conflicting or ambiguous alternatives from a
    // configuration set, if that information was not already provided by the
    // parser.
    //
    // @param ReportedAlts The set of conflicting or ambiguous alternatives, as
    // Reported by the parser.
    // @param configs The conflicting or ambiguous configuration set.
    // @return Returns {@code ReportedAlts} if it is not {@code nil}, otherwise
    // returns the set of alternatives represented in {@code configs}.
    function getConflictingAlts(BitSet? ReportedAlts, ATNConfigSet set) returns BitSet {
        if ReportedAlts !is () {
            return ReportedAlts;
        }
        BitSet result = newBitSet();
        foreach ATNConfig c in set.configs {
            result.add(c.getAlt());
        }

        return result;
    }
}

//goland:noinspection GoUnusedExportedFunction
public function newDiagnosticErrorListener(boolean exactOnly) returns DiagnosticErrorListener {

    DiagnosticErrorListener n = new;

    // whether all ambiguities or only exact ambiguities are Reported.
    n.exactOnly = exactOnly;
    return n;
}
