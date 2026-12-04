// Copyright (c) 2012-2022 The ANTLR Project. All rights reserved.
// Use of this file is governed by the BSD 3-clause license that
// can be found in the LICENSE.txt file in the project root.

import ballerina/io;

// ClosureBusy is a store of ATNConfigs and is a tiny abstraction layer over
// a standard JStore so that we can use Lazy instantiation of the JStore, mostly
// to avoid polluting the stats module with a ton of JStore instances with nothing in them.
public class ClosureBusy {
    JStore? bMap = ();
    string desc = "";

    public function put(ATNConfig config) returns [ATNConfig?, boolean] {
        if self.bMap is () {
            self.bMap = newJStore(aConfEqInst, ClosureBusyCollection, self.desc);
        }
        var [v, ok] = (<JStore>self.bMap).put(config);
        return [<ATNConfig?>v, ok];
    }
}

// NewClosureBusy creates a new ClosureBusy instance used to avoid infinite recursion for right-recursive rules
public function newClosureBusy(string desc) returns ClosureBusy {
    ClosureBusy c = new;
    c.desc = desc;
    return c;
}

public class ParserATNSimulator {
    *IATNSimulator;

    BaseATNSimulator base = new;

    Parser? parser = ();
    int predictionMode = 0;
    TokenStream? input = ();
    int startIndex = 0;
    DFA? dfa = ();
    JPCMap? mergeCache = ();
    ParserRuleContext? outerContext = ();

    public function sharedContextCache() returns PredictionContextCache? => self.base.sharedContextCache();

    public function ATN() returns ATN? => self.base.ATN();

    public function decisionToDFA() returns DFA[] => self.base.decisionToDFA();

    function getCachedContext(PredictionContext? context) returns PredictionContext? => self.base.getCachedContext(context);

    public function getPredictionMode() returns int {
        return self.predictionMode;
    }

    public function setPredictionMode(int v) {
        self.predictionMode = v;
    }

    public function reset() {
    }

    //goland:noinspection GoBoolExpressions
    public function adaptivePredict(BaseParser parser, TokenStream input, int decision, ParserRuleContext? outerContext0) returns int {
        ParserRuleContext? outerContext = outerContext0;
        if runtimeConfig.parserATNSimulatorDebug || runtimeConfig.parserATNSimulatorTraceATNSim {
            io:println("adaptivePredict decision " + decision.toString() +
                    " exec LA(1)==" + self.getLookaheadName(input) +
                    " line " + (<Token>input.LT(1)).getLine().toString() + ":" +
                    (<Token>input.LT(1)).getColumn().toString());
        }
        self.input = input;
        self.startIndex = input.index();
        self.outerContext = outerContext;

        DFA dfa = self.base.decisionToDFA_[decision];
        self.dfa = dfa;
        int m = input.mark();
        int index = input.index();

        // Go: defer func() { ... }(): the deferred cleanup runs before the return below.

        // Now we are certain to have a specific decision's DFA
        // But, do we still need an initial state?
        DFAState? s0;
        // Go: p.atn.stateMu.RLock() ... p.atn.stateMu.RUnlock()
        if dfa.getPrecedenceDfa() {
            // Go: p.atn.edgeMu.RLock() ... p.atn.edgeMu.RUnlock(); Java takes no lock here.
            // the start state for a precedence DFA depends on the current
            // parser precedence, and is provided by a DFA method.
            s0 = dfa.getPrecedenceStartState((<Parser>self.parser).getPrecedence());
        } else {
            // the start state for a "regular" DFA is just s0
            // The read is the DFA's locked method, as in the lexer (lock decision, D188).
            s0 = dfa.getS0Locked();
        }

        if s0 is () {
            if outerContext is () {
                outerContext = ParserRuleContextEmpty;
            }
            if runtimeConfig.parserATNSimulatorDebug {
                io:println("predictATN decision " + dfa.decision.toString() +
                        " exec LA(1)==" + self.getLookaheadName(input) +
                        ", outerContext=" + (<ParserRuleContext>outerContext).toString((<Parser>self.parser).getRuleNames(), ()));
            }
            boolean fullCtx = false;
            ATNConfigSet s0Closure = self.computeStartState(<ATNState>dfa.atnStartState, ParserRuleContextEmpty, fullCtx);

            // Go: p.atn.stateMu.Lock() ... p.atn.stateMu.Unlock() around the if; Java locks only
            // inside addDFAState and setPrecedenceStartState, as the port does (lock decision).
            if dfa.getPrecedenceDfa() {
                // If p is a precedence DFA, we use applyPrecedenceFilter
                // to convert the computed start state to a precedence start
                // state. We then use DFA.setPrecedenceStartState to set the
                // appropriate start state for the precedence level rather
                // than simply setting DFA.s0.
                //
                // Go: dfa.s0.configs = s0Closure
                DFAState precedenceState = <DFAState>dfa.s0;
                precedenceState.configs = s0Closure;
                s0Closure = self.applyPrecedenceFilter(s0Closure);
                s0 = self.addDFAState(dfa, newDFAState(-1, s0Closure));
                // Go: p.atn.edgeMu.Lock() ... p.atn.edgeMu.Unlock(); setPrecedenceStartState locks s0.
                dfa.setPrecedenceStartState((<Parser>self.parser).getPrecedence(), s0);
            } else {
                s0 = self.addDFAState(dfa, newDFAState(-1, s0Closure));
                // Publish s0 under the DFA's own lock, pairing with getS0Locked (R-2b-3, D218).
                dfa.setS0Locked(s0);
            }
        }

        var [alt, re] = self.execATN(dfa, <DFAState>s0, input, index, outerContext);
        parser.setError(re);
        if runtimeConfig.parserATNSimulatorDebug {
            io:println("DFA after predictATN: " + dfa.toString((<Parser>self.parser).getLiteralNames(), ()));
        }

        // The deferred function:
        self.dfa = ();
        self.mergeCache = (); // whack cache after each prediction
        // Do not attempt to run a GC now that we're done with the cache as makes the
        // GC overhead terrible for badly formed grammars and has little effect on well formed
        // grammars.
        // I have made some extra effort to try and reduce memory pressure by reusing allocations when
        // possible. However, it can only have a limited effect. The real solution is to encourage grammar
        // authors to think more carefully about their grammar and to use the new antlr.stats tag to inspect
        // what is happening at runtime, along with using the error listener to report ambiguities.

        input.seek(index);
        input.release(m);
        return alt;

    }

    // execATN performs ATN simulation to compute a predicted alternative based
    // upon the remaining input, but also updates the DFA cache to avoid
    // having to traverse the ATN again for the same input sequence.
    //
    // There are some key conditions we're looking for after computing a new
    // set of ATN configs (proposed DFA state):
    //
    //   - If the set is empty, there is no viable alternative for current symbol
    //   - Does the state uniquely predict an alternative?
    //   - Does the state have a conflict that would prevent us from
    //     putting it on the work list?
    //
    // We also have some key operations to do:
    //
    //   - Add an edge from previous DFA state to potentially NewDFA state, D,
    //   - Upon current symbol but only if adding to work list, which means in all
    //     cases except no viable alternative (and possibly non-greedy decisions?)
    //   - Collecting predicates and adding semantic context to DFA accept states
    //   - adding rule context to context-sensitive DFA accept states
    //   - Consuming an input symbol
    //   - Reporting a conflict
    //   - Reporting an ambiguity
    //   - Reporting a context sensitivity
    //   - Reporting insufficient predicates
    //
    // Cover these cases:
    //
    //   - dead end
    //   - single alt
    //   - single alt + predicates
    //   - conflict
    //   - conflict + predicates
    //
    //goland:noinspection GoBoolExpressions
    function execATN(DFA dfa, DFAState s0, TokenStream input, int startIndex, ParserRuleContext? outerContext) returns [int, RecognitionException?] {

        if runtimeConfig.parserATNSimulatorDebug || runtimeConfig.parserATNSimulatorTraceATNSim {
            io:println("execATN decision " + dfa.decision.toString() +
                    ", DFA state " + s0.toString() +
                    ", LA(1)==" + self.getLookaheadName(input) +
                    " line " + (<Token>input.LT(1)).getLine().toString() + ":" + (<Token>input.LT(1)).getColumn().toString());
        }

        DFAState previousD = s0;

        if runtimeConfig.parserATNSimulatorDebug {
            io:println("s0 = " + s0.toString());
        }
        int t = input.LA(1);
        while true { // for more work
            // Go: D := p.getExistingTargetState(previousD, t); if D == nil { D = p.computeTargetState(dfa, previousD, t) }
            DFAState? D0 = self.getExistingTargetState(previousD, t);
            DFAState D = D0 is () ? self.computeTargetState(dfa, previousD, t) : D0;
            if D === ATNSimulatorError {
                // if any configs in previous dipped into outer context, that
                // means that input up to t actually finished entry rule
                // at least for SLL decision. Full LL doesn't dip into outer
                // so don't need special case.
                // We will get an error no matter what so delay until after
                // decision better error message. Also, no reachable target
                // ATN states in SLL implies LL will also get nowhere.
                // If conflict in states that dip out, choose min since we
                // will get error no matter what.
                NoViableAltException e = self.noViableAlt(input, outerContext, previousD.configs, startIndex);
                input.seek(startIndex);
                int alt = self.getSynValidOrSemInvalidAltThatFinishedDecisionEntryRule(previousD.configs, outerContext);
                if alt != ATNInvalidAltNumber {
                    return [alt, ()];
                }
                (<Parser>self.parser).setError(e);
                return [ATNInvalidAltNumber, e];
            }
            if D.requiresFullContext && self.predictionMode != PredictionModeSLL {
                // IF PREDS, MIGHT RESOLVE TO SINGLE ALT => SLL (or syntax error)
                BitSet? conflictingAlts = D.configs.conflictingAlts;
                PredPrediction[]? predicates = D.predicates;
                if predicates !is () {
                    if runtimeConfig.parserATNSimulatorDebug {
                        io:println("DFA state has preds in DFA sim LL fail-over");
                    }
                    int conflictIndex = input.index();
                    if conflictIndex != startIndex {
                        input.seek(startIndex);
                    }
                    BitSet evaluated = self.evalSemanticContext(predicates, outerContext, true);
                    conflictingAlts = evaluated;
                    if evaluated.length() == 1 {
                        if runtimeConfig.parserATNSimulatorDebug {
                            io:println("Full LL avoided");
                        }
                        return [evaluated.minValue(), ()];
                    }
                    if conflictIndex != startIndex {
                        // restore the index so Reporting the fallback to full
                        // context occurs with the index at the correct spot
                        input.seek(conflictIndex);
                    }
                }
                if runtimeConfig.parserATNSimulatorDFADebug {
                    io:println("ctx sensitive state " + (<ParserRuleContext>outerContext).toString((), ()) + " in " + D.toString());
                }
                boolean fullCtx = true;
                ATNConfigSet s0Closure = self.computeStartState(<ATNState>dfa.atnStartState, outerContext, fullCtx);
                self.reportAttemptingFullContext(dfa, conflictingAlts, D.configs, startIndex, input.index());
                var [alt, re] = self.execATNWithFullContext(dfa, D, s0Closure, input, startIndex, outerContext);
                return [alt, re];
            }
            if D.isAcceptState {
                PredPrediction[]? predicates = D.predicates;
                if predicates is () {
                    return [D.prediction, ()];
                }
                int stopIndex = input.index();
                input.seek(startIndex);
                BitSet alts = self.evalSemanticContext(predicates, outerContext, true);

                match alts.length() {
                    0 => {
                        return [ATNInvalidAltNumber, self.noViableAlt(input, outerContext, D.configs, startIndex)];
                    }
                    1 => {
                        return [alts.minValue(), ()];
                    }
                    _ => {
                        // Report ambiguity after predicate evaluation to make sure the correct set of ambig alts is Reported.
                        self.reportAmbiguity(dfa, D, startIndex, stopIndex, false, alts, D.configs);
                        return [alts.minValue(), ()];
                    }
                }
            }
            previousD = D;

            if t != TokenEOF {
                input.consume();
                t = input.LA(1);
            }
        }
    }

    // Get an existing target state for an edge in the DFA. If the target state
    // for the edge has not yet been computed or is otherwise not available,
    // p method returns {@code nil}.
    //
    // @param previousD The current DFA state
    // @param t The next input symbol
    // @return The existing target DFA state for the given input symbol
    // {@code t}, or {@code nil} if the target state for p edge is not
    // already cached

    function getExistingTargetState(DFAState previousD, int t) returns DFAState? {
        if t + 1 < 0 {
            return ();
        }

        // Go: p.atn.edgeMu.RLock(); defer p.atn.edgeMu.RUnlock(); the read, with Go's tests that
        // the edges are not nil and hold index t+1, is previousD's locked method (lock decision,
        // D189).
        return previousD.getEdgeLocked(t + 1);
    }

    // Compute a target state for an edge in the DFA, and attempt to add the
    // computed state and corresponding edge to the DFA.
    //
    // @param dfa The DFA
    // @param previousD The current DFA state
    // @param t The next input symbol
    //
    // @return The computed target DFA state for the given input symbol
    // {@code t}. If {@code t} does not lead to a valid DFA state, p method
    // returns {@link //ERROR}.
    //
    //goland:noinspection GoBoolExpressions
    function computeTargetState(DFA dfa, DFAState previousD, int t) returns DFAState {
        ATNConfigSet? reach = self.computeReachSet(previousD.configs, t, false);

        if reach is () {
            _ = self.addDFAEdge(dfa, previousD, t, ATNSimulatorError);
            return ATNSimulatorError;
        }
        // create new target state we'll add to DFA after it's complete
        DFAState D = newDFAState(-1, reach);

        int predictedAlt = self.getUniqueAlt(reach);

        if runtimeConfig.parserATNSimulatorDebug {
            BitSet[] altSubSets = predictionModegetConflictingAltSubsets(reach);
            io:println("SLL altSubSets=" + sprint(altSubSets) +
                    ", previous=" + previousD.configs.toString() +
                    ", configs=" + reach.toString() +
                    ", predict=" + predictedAlt.toString() +
                    ", allSubsetsConflict=" +
                    predictionModeallSubsetsConflict(altSubSets).toString() +
                    ", conflictingAlts=" + self.getConflictingAlts(reach).toString());
        }
        if predictedAlt != ATNInvalidAltNumber {
            // NO CONFLICT, UNIQUELY PREDICTED ALT
            D.isAcceptState = true;
            D.configs.uniqueAlt = predictedAlt;
            D.setPrediction(predictedAlt);
        } else if predictionModehasSLLConflictTerminatingPrediction(self.predictionMode, reach) {
            // MORE THAN ONE VIABLE ALTERNATIVE
            D.configs.conflictingAlts = self.getConflictingAlts(reach);
            D.requiresFullContext = true;
            // in SLL-only mode, we will stop at p state and return the minimum alt
            D.isAcceptState = true;
            D.setPrediction((<BitSet>D.configs.conflictingAlts).minValue());
        }
        if D.isAcceptState && D.configs.hasSemanticContext {
            self.predicateDFAState(D, <DecisionState>(<ATN>self.base.atn).getDecisionState(dfa.decision));
            if D.predicates !is () {
                D.setPrediction(ATNInvalidAltNumber);
            }
        }
        // all adds to dfa are done after we've created full D state
        // Go: D = p.addDFAEdge(dfa, previousD, t, D); return D
        return <DFAState>self.addDFAEdge(dfa, previousD, t, D);
    }

    function predicateDFAState(DFAState dfaState, DecisionState decisionState) {
        // We need to test all predicates, even in DFA states that
        // uniquely predict alternative.
        int nalts = decisionState.getTransitions().length();
        // Update DFA so reach becomes accept state with (predicate,alt)
        // pairs if preds found for conflicting alts
        BitSet altsToCollectPredsFrom = <BitSet>self.getConflictingAltsOrUniqueAlt(dfaState.configs);
        SemanticContext?[]? altToPred = self.getPredsForAmbigAlts(altsToCollectPredsFrom, dfaState.configs, nalts);
        if altToPred !is () {
            dfaState.predicates = self.getPredicatePredictions(altsToCollectPredsFrom, altToPred);
            dfaState.setPrediction(ATNInvalidAltNumber); // make sure we use preds
        } else {
            // There are preds in configs but they might go away
            // when OR'd together like {p}? || NONE == NONE. If neither
            // alt has preds, resolve to min alt
            dfaState.setPrediction(altsToCollectPredsFrom.minValue());
        }
    }

    // comes back with reach.uniqueAlt set to a valid alt
    //
    //goland:noinspection GoBoolExpressions
    function execATNWithFullContext(DFA dfa, DFAState D, ATNConfigSet s0, TokenStream input, int startIndex, ParserRuleContext? outerContext) returns [int, RecognitionException?] {

        if runtimeConfig.parserATNSimulatorDebug || runtimeConfig.parserATNSimulatorTraceATNSim {
            io:println("execATNWithFullContext " + s0.toString());
        }

        boolean fullCtx = true;
        boolean foundExactAmbig = false;
        ATNConfigSet? reach = ();
        ATNConfigSet previous = s0;
        input.seek(startIndex);
        int t = input.LA(1);
        int predictedAlt = -1;

        while true { // for more work
            // Go: reach = p.computeReachSet(previous, t, fullCtx); r is reach, narrowed (E22).
            ATNConfigSet? r = self.computeReachSet(previous, t, fullCtx);
            reach = r;
            if r is () {
                // if any configs in previous dipped into outer context, that
                // means that input up to t actually finished entry rule
                // at least for LL decision. Full LL doesn't dip into outer
                // so don't need special case.
                // We will get an error no matter what so delay until after
                // decision better error message. Also, no reachable target
                // ATN states in SLL implies LL will also get nowhere.
                // If conflict in states that dip out, choose min since we
                // will get error no matter what.
                // K128: construct NoViableAltException before rewinding input, as Java does
                // (ParserATNSimulator.java:653-659); Go sought back to startIndex first.
                NoViableAltException e = self.noViableAlt(input, outerContext, previous, startIndex);
                input.seek(startIndex);
                int alt = self.getSynValidOrSemInvalidAltThatFinishedDecisionEntryRule(previous, outerContext);
                if alt != ATNInvalidAltNumber {
                    return [alt, ()];
                }
                return [alt, e];
            }
            BitSet[] altSubSets = predictionModegetConflictingAltSubsets(r);
            if runtimeConfig.parserATNSimulatorDebug {
                io:println("LL altSubSets=" + sprint(altSubSets) + ", predict=" +
                        predictionModegetUniqueAlt(altSubSets).toString() + ", resolvesToJustOneViableAlt=" +
                        predictionModeresolvesToJustOneViableAlt(altSubSets).toString());
            }
            r.uniqueAlt = self.getUniqueAlt(r);
            // unique prediction?
            if r.uniqueAlt != ATNInvalidAltNumber {
                predictedAlt = r.uniqueAlt;
                break;
            }
            if self.predictionMode != PredictionModeLLExactAmbigDetection {
                predictedAlt = predictionModeresolvesToJustOneViableAlt(altSubSets);
                if predictedAlt != ATNInvalidAltNumber {
                    break;
                }
            } else {
                // In exact ambiguity mode, we never try to terminate early.
                // Just keeps scarfing until we know what the conflict is
                if predictionModeallSubsetsConflict(altSubSets) && predictionModeallSubsetsEqual(altSubSets) {
                    foundExactAmbig = true;
                    predictedAlt = predictionModegetSingleViableAlt(altSubSets);
                    break;
                }
                // else there are multiple non-conflicting subsets or
                // we're not sure what the ambiguity is yet.
                // So, keep going.
            }
            previous = r;
            if t != TokenEOF {
                input.consume();
                t = input.LA(1);
            }
        }
        ATNConfigSet reached = <ATNConfigSet>reach;
        // If the configuration set uniquely predicts an alternative,
        // without conflict, then we know that it's a full LL decision
        // not SLL.
        if reached.uniqueAlt != ATNInvalidAltNumber {
            self.reportContextSensitivity(dfa, predictedAlt, reached, startIndex, input.index());
            return [predictedAlt, ()];
        }
        // We do not check predicates here because we have checked them
        // on-the-fly when doing full context prediction.

        //
        // In non-exact ambiguity detection mode, we might	actually be able to
        // detect an exact ambiguity, but I'm not going to spend the cycles
        // needed to check. We only emit ambiguity warnings in exact ambiguity
        // mode.
        //
        // For example, we might know that we have conflicting configurations.
        // But, that does not mean that there is no way forward without a
        // conflict. It's possible to have non-conflicting alt subsets as in:
        //
        // altSubSets=[{1, 2}, {1, 2}, {1}, {1, 2}]
        //
        // from
        //
        //    [(17,1,[5 $]), (13,1,[5 10 $]), (21,1,[5 10 $]), (11,1,[$]),
        //     (13,2,[5 10 $]), (21,2,[5 10 $]), (11,2,[$])]
        //
        // In p case, (17,1,[5 $]) indicates there is some next sequence that
        // would resolve p without conflict to alternative 1. Any other viable
        // next sequence, however, is associated with a conflict.  We stop
        // looking for input because no amount of further lookahead will alter
        // the fact that we should predict alternative 1.  We just can't say for
        // sure that there is an ambiguity without looking further.

        self.reportAmbiguity(dfa, D, startIndex, input.index(), foundExactAmbig, reached.alts(), reached);

        return [predictedAlt, ()];
    }

    //goland:noinspection GoBoolExpressions
    function computeReachSet(ATNConfigSet closure, int t, boolean fullCtx) returns ATNConfigSet? {
        if self.mergeCache is () {
            self.mergeCache = newJPCMap(ReachSetCollection, "Merge cache for computeReachSet()");
        }
        ATNConfigSet intermediate = newATNConfigSet(fullCtx);

        // Configurations already in a rule stop state indicate reaching the end
        // of the decision rule (local context) or end of the start rule (full
        // context). Once reached, these configurations are never updated by a
        // closure operation, so they are handled separately for the performance
        // advantage of having a smaller intermediate set when calling closure.
        //
        // For full-context reach operations, separate handling is required to
        // ensure that the alternative Matching the longest overall sequence is
        // chosen when multiple such configurations can Match the input.

        ATNConfig[]? skippedStopStates = ();

        // First figure out where we can reach on input t
        foreach ATNConfig c in closure.configs {
            if runtimeConfig.parserATNSimulatorDebug {
                io:println("testing " + self.getTokenName(t) + " at " + c.toString());
            }

            if c.getState() is RuleStopState {
                if fullCtx || t == TokenEOF {
                    // Go: skippedStopStates = append(skippedStopStates, c)
                    ATNConfig[]? skipped = skippedStopStates;
                    if skipped is () {
                        skippedStopStates = [c];
                    } else {
                        skipped.push(c);
                    }
                    if runtimeConfig.parserATNSimulatorDebug {
                        io:println("added " + c.toString() + " to SkippedStopStates");
                    }
                }
                continue;
            }

            foreach Transition trans in (<ATNState>c.getState()).getTransitions() {
                ATNState? target = self.getReachableTarget(trans, t);
                if target !is () {
                    ATNConfig cfg = newATNConfig4(c, target);
                    _ = intermediate.add(cfg, self.mergeCache);
                    if runtimeConfig.parserATNSimulatorDebug {
                        io:println("added " + cfg.toString() + " to intermediate");
                    }
                }
            }
        }

        // Now figure out where the reach operation can take us...
        ATNConfigSet? reach = ();

        // This block optimizes the reach operation for intermediate sets which
        // trivially indicate a termination state for the overall
        // AdaptivePredict operation.
        //
        // The conditions assume that intermediate
        // contains all configurations relevant to the reach set, but p
        // condition is not true when one or more configurations have been
        // withheld in SkippedStopStates, or when the current symbol is EOF.
        //
        if skippedStopStates is () && t != TokenEOF {
            if intermediate.configs.length() == 1 {
                // Don't pursue the closure if there is just one state.
                // It can only have one alternative just add to result
                // Also don't pursue the closure if there is unique alternative
                // among the configurations.
                reach = intermediate;
            } else if self.getUniqueAlt(intermediate) != ATNInvalidAltNumber {
                // Also don't pursue the closure if there is unique alternative
                // among the configurations.
                reach = intermediate;
            }
        }
        // If the reach set could not be trivially determined, perform a closure
        // operation on the intermediate set to compute its initial value.
        //
        if reach is () {
            reach = newATNConfigSet(fullCtx);
            ClosureBusy closureBusy = newClosureBusy("ParserATNSimulator.computeReachSet() make a closureBusy");
            boolean treatEOFAsEpsilon = t == TokenEOF;
            int amount = intermediate.configs.length();
            foreach int k in 0 ..< amount {
                self.closure(intermediate.configs[k], <ATNConfigSet>reach, closureBusy, false, fullCtx, treatEOFAsEpsilon);
            }
        }
        if t == TokenEOF {
            // After consuming EOF no additional input is possible, so we are
            // only interested in configurations which reached the end of the
            // decision rule (local context) or end of the start rule (full
            // context). Update reach to contain only these configurations. This
            // handles both explicit EOF transitions in the grammar and implicit
            // EOF transitions following the end of the decision or start rule.
            //
            // When reach==intermediate, no closure operation was performed. In
            // p case, removeAllConfigsNotInRuleStopState needs to check for
            // reachable rule stop states as well as configurations already in
            // a rule stop state.
            //
            // This is handled before the configurations in SkippedStopStates,
            // because any configurations potentially added from that list are
            // already guaranteed to meet this condition whether it's
            // required.
            //
            ATNConfigSet r = <ATNConfigSet>reach;
            reach = self.removeAllConfigsNotInRuleStopState(r, r.'equals(intermediate));
        }
        // If SkippedStopStates!=nil, then it contains at least one
        // configuration. For full-context reach operations, these
        // configurations reached the end of the start rule, in which case we
        // only add them back to reach if no configuration during the current
        // closure operation reached such a state. This ensures AdaptivePredict
        // chooses an alternative Matching the longest overall sequence when
        // multiple alternatives are viable.
        //
        ATNConfig[]? skipped = skippedStopStates;
        if skipped !is () && ((!fullCtx) || (!predictionModehasConfigInRuleStopState(<ATNConfigSet>reach))) {
            foreach int l in 0 ..< skipped.length() {
                _ = (<ATNConfigSet>reach).add(skipped[l], self.mergeCache);
            }
        }

        if runtimeConfig.parserATNSimulatorTraceATNSim {
            io:println("computeReachSet " + closure.toString() + " -> " + (<ATNConfigSet>reach).toString());
        }

        if (<ATNConfigSet>reach).configs.length() == 0 {
            return ();
        }

        return reach;
    }

    // removeAllConfigsNotInRuleStopState returns a configuration set containing only the configurations from
    // configs which are in a [RuleStopState]. If all
    // configurations in configs are already in a rule stop state, this
    // method simply returns configs.
    //
    // When lookToEndOfRule is true, this method uses
    // [ATN].[NextTokens] for each configuration in configs which is
    // not already in a rule stop state to see if a rule stop state is reachable
    // from the configuration via epsilon-only transitions.
    //
    // When lookToEndOfRule is true, this method checks for rule stop states
    // reachable by epsilon-only transitions from each configuration in
    // configs.
    //
    // The func returns configs if all configurations in configs are in a
    // rule stop state, otherwise it returns a new configuration set containing only
    // the configurations from configs which are in a rule stop state
    function removeAllConfigsNotInRuleStopState(ATNConfigSet configs, boolean lookToEndOfRule) returns ATNConfigSet {
        if predictionModeallConfigsInRuleStopStates(configs) {
            return configs;
        }
        ATNConfigSet result = newATNConfigSet(configs.fullCtx);
        foreach ATNConfig config in configs.configs {
            if config.getState() is RuleStopState {
                _ = result.add(config, self.mergeCache);
                continue;
            }
            if lookToEndOfRule && (<ATNState>config.getState()).getEpsilonOnlyTransitions() {
                IntervalSet NextTokens = (<ATN>self.base.atn).nextTokens(<ATNState>config.getState(), ());
                if NextTokens.contains(TokenEpsilon) {
                    ATNState? endOfRuleState = (<ATN>self.base.atn).ruleToStopState[(<ATNState>config.getState()).getRuleIndex()];
                    _ = result.add(newATNConfig4(config, endOfRuleState), self.mergeCache);
                }
            }
        }
        return result;
    }

    //goland:noinspection GoBoolExpressions
    function computeStartState(ATNState a, RuleContext? ctx, boolean fullCtx) returns ATNConfigSet {
        // always at least the implicit call to start rule
        PredictionContext initialContext = predictionContextFromRuleContext(<ATN>self.base.atn, ctx);
        ATNConfigSet configs = newATNConfigSet(fullCtx);
        if runtimeConfig.parserATNSimulatorDebug || runtimeConfig.parserATNSimulatorTraceATNSim {
            io:println("computeStartState from ATN state " + a.toString() +
                    " initialContext=" + initialContext.toString());
        }

        foreach int i in 0 ..< a.getTransitions().length() {
            ATNState? target = a.getTransitions()[i].getTarget();
            ATNConfig c = newATNConfig6(target, i + 1, initialContext);
            ClosureBusy closureBusy = newClosureBusy("ParserATNSimulator.computeStartState() make a closureBusy");
            self.closure(c, configs, closureBusy, true, fullCtx, false);
        }
        return configs;
    }

    // applyPrecedenceFilter transforms the start state computed by
    // [computeStartState] to the special start state used by a
    // precedence [DFA] for a particular precedence value. The transformation
    // process applies the following changes to the start state's configuration
    // set.
    //
    //  1. Evaluate the precedence predicates for each configuration using
    //     [SemanticContext].evalPrecedence.
    //  2. Remove all configurations which predict an alternative greater than
    //     1, for which another configuration that predicts alternative 1 is in the
    //     same ATN state with the same prediction context.
    //
    // Transformation 2 is valid for the following reasons:
    //
    //   - The closure block cannot contain any epsilon transitions which bypass
    //     the body of the closure, so all states reachable via alternative 1 are
    //     part of the precedence alternatives of the transformed left-recursive
    //     rule.
    //   - The "primary" portion of a left recursive rule cannot contain an
    //     epsilon transition, so the only way an alternative other than 1 can exist
    //     in a state that is also reachable via alternative 1 is by nesting calls
    //     to the left-recursive rule, with the outer calls not being at the
    //     preferred precedence level.
    //
    // The prediction context must be considered by this filter to address
    // situations like the following:
    //
    //	grammar TA
    //	prog: statement* EOF
    //	statement: letterA | statement letterA 'b'
    //	letterA: 'a'
    //
    // In the above grammar, the [ATN] state immediately before the token
    // reference 'a' in letterA is reachable from the left edge
    // of both the primary and closure blocks of the left-recursive rule
    // statement. The prediction context associated with each of these
    // configurations distinguishes between them, and prevents the alternative
    // which stepped out to prog, and then back in to statement
    // from being eliminated by the filter.
    //
    // The func returns the transformed configuration set representing the start state
    // for a precedence [DFA] at a particular precedence level (determined by
    // calling [Parser].getPrecedence).
    function applyPrecedenceFilter(ATNConfigSet configs) returns ATNConfigSet {

        // Go: map[int]*PredictionContext, keyed by the state number's text (section 3.5).
        map<PredictionContext?> statesFromAlt1 = {};
        ATNConfigSet configSet = newATNConfigSet(configs.fullCtx);

        foreach ATNConfig config in configs.configs {
            // handle alt 1 first
            if config.getAlt() != 1 {
                continue;
            }
            SemanticContext? updatedContext = (<SemanticContext>config.getSemanticContext()).evalPrecedence(<Parser>self.parser, self.outerContext);
            if updatedContext is () {
                // the configuration was eliminated
                continue;
            }
            statesFromAlt1[(<ATNState>config.getState()).getStateNumber().toString()] = config.getContext();
            if updatedContext !== config.getSemanticContext() {
                _ = configSet.add(newATNConfig2(config, updatedContext), self.mergeCache);
            } else {
                _ = configSet.add(config, self.mergeCache);
            }
        }
        foreach ATNConfig config in configs.configs {

            if config.getAlt() == 1 {
                // already handled
                continue;
            }
            // In the future, p elimination step could be updated to also
            // filter the prediction context for alternatives predicting alt>1
            // (basically a graph subtraction algorithm).
            if !config.getPrecedenceFilterSuppressed() {
                PredictionContext? context = statesFromAlt1[(<ATNState>config.getState()).getStateNumber().toString()];
                if context !is () && context.'equals(config.getContext()) {
                    // eliminated
                    continue;
                }
            }
            _ = configSet.add(config, self.mergeCache);
        }
        return configSet;
    }

    function getReachableTarget(Transition trans, int ttype) returns ATNState? {
        if trans.matches(ttype, 0, (<ATN>self.base.atn).maxTokenType) {
            return trans.getTarget();
        }

        return ();
    }

    //goland:noinspection GoBoolExpressions
    function getPredsForAmbigAlts(BitSet ambigAlts, ATNConfigSet configs, int nalts) returns SemanticContext?[]? {

        SemanticContext?[] altToPred = [];
        altToPred.setLength(nalts + 1);
        foreach ATNConfig c in configs.configs {
            if ambigAlts.contains(c.getAlt()) {
                altToPred[c.getAlt()] = semanticContextorContext(altToPred[c.getAlt()], c.getSemanticContext());
            }
        }
        int nPredAlts = 0;
        int i = 1;
        while i <= nalts {
            SemanticContext? pred = altToPred[i];
            if pred is () {
                altToPred[i] = SemanticContextNone;
            } else if pred !== SemanticContextNone {
                nPredAlts += 1;
            }
            i += 1;
        }
        // Go: altToPred = nil; the result is a separate optional local.
        SemanticContext?[]? result = altToPred;
        // unambiguous alts are nil in altToPred
        if nPredAlts == 0 {
            result = ();
        }
        if runtimeConfig.parserATNSimulatorDebug {
            io:println("getPredsForAmbigAlts result " + sprint(result));
        }
        return result;
    }

    function getPredicatePredictions(BitSet? ambigAlts, SemanticContext?[] altToPred) returns PredPrediction[]? {
        PredPrediction[] pairs = [];
        boolean containsPredicate = false;
        foreach int i in 1 ..< altToPred.length() {
            SemanticContext? pred = altToPred[i];
            // un-predicated is indicated by SemanticContextNONE
            if ambigAlts !is () && ambigAlts.contains(i) {
                pairs.push(newPredPrediction(pred, i));
            }
            if pred !== SemanticContextNone {
                containsPredicate = true;
            }
        }
        if !containsPredicate {
            return ();
        }
        return pairs;
    }

    // getSynValidOrSemInvalidAltThatFinishedDecisionEntryRule is used to improve the localization of error messages by
    // choosing an alternative rather than panic a NoViableAltException in particular prediction scenarios where the
    // Error state was reached during [ATN] simulation.
    //
    // The default implementation of this method uses the following
    // algorithm to identify an [ATN] configuration which successfully parsed the
    // decision entry rule. Choosing such an alternative ensures that the
    // [ParserRuleContext] returned by the calling rule will be complete
    // and valid, and the syntax error will be Reported later at a more
    // localized location.
    //
    //   - If a syntactically valid path or paths reach the end of the decision rule, and
    //     they are semantically valid if predicated, return the min associated alt.
    //   - Else, if a semantically invalid but syntactically valid path exist
    //     or paths exist, return the minimum associated alt.
    //   - Otherwise, return [ATNInvalidAltNumber].
    //
    // In some scenarios, the algorithm described above could predict an
    // alternative which will result in a [FailedPredicateException] in
    // the parser. Specifically, this could occur if the only configuration
    // capable of successfully parsing to the end of the decision rule is
    // blocked by a semantic predicate. By choosing this alternative within
    // [AdaptivePredict] instead of panic a [NoViableAltException], the resulting
    // [FailedPredicateException] in the parser will identify the specific
    // predicate which is preventing the parser from successfully parsing the
    // decision rule, which helps developers identify and correct logic errors
    // in semantic predicates.
    //
    // pass in the configs holding ATN configurations which were valid immediately before
    // the ERROR state was reached, outerContext as the initial parser context from the paper
    // or the parser stack at the instant before prediction commences.
    //
    // The func returns the value to return from [AdaptivePredict], or
    // [ATNInvalidAltNumber] if a suitable alternative was not
    // identified and [AdaptivePredict] should report an error instead.
    function getSynValidOrSemInvalidAltThatFinishedDecisionEntryRule(ATNConfigSet configs, ParserRuleContext? outerContext) returns int {
        ATNConfigSet[] cfgs = self.splitAccordingToSemanticValidity(configs, outerContext);
        ATNConfigSet semValidConfigs = cfgs[0];
        ATNConfigSet semInvalidConfigs = cfgs[1];
        int alt = self.getAltThatFinishedDecisionEntryRule(semValidConfigs);
        if alt != ATNInvalidAltNumber { // semantically/syntactically viable path exists
            return alt;
        }
        // Is there a syntactically valid path with a failed pred?
        if semInvalidConfigs.configs.length() > 0 {
            alt = self.getAltThatFinishedDecisionEntryRule(semInvalidConfigs);
            if alt != ATNInvalidAltNumber { // syntactically viable path exists
                return alt;
            }
        }
        return ATNInvalidAltNumber;
    }

    public function getAltThatFinishedDecisionEntryRule(ATNConfigSet configs) returns int {
        IntervalSet alts = newIntervalSet();

        foreach ATNConfig c in configs.configs {
            boolean ok = c.getState() is RuleStopState;

            if c.getReachesIntoOuterContext() > 0 || (ok && (<PredictionContext>c.getContext()).hasEmptyPath()) {
                alts.addOne(c.getAlt());
            }
        }
        if alts.length() == 0 {
            return ATNInvalidAltNumber;
        }

        return alts.first();
    }

    // Walk the list of configurations and split them according to
    //  those that have preds evaluating to true/false.  If no pred, assume
    //  true pred and include in succeeded set.  Returns Pair of sets.
    //
    //  Create a NewSet so as not to alter the incoming parameter.
    //
    //  Assumption: the input stream has been restored to the starting point
    //  prediction, which is where predicates need to evaluate.

    // (Go declares ATNConfigSetPair here; the class follows ParserATNSimulator.)

    function splitAccordingToSemanticValidity(ATNConfigSet configs, ParserRuleContext? outerContext) returns ATNConfigSet[] {
        ATNConfigSet succeeded = newATNConfigSet(configs.fullCtx);
        ATNConfigSet failed = newATNConfigSet(configs.fullCtx);

        foreach ATNConfig c in configs.configs {
            if c.getSemanticContext() !== SemanticContextNone {
                boolean predicateEvaluationResult = (<SemanticContext>c.getSemanticContext()).evaluate(<Parser>self.parser, outerContext);
                if predicateEvaluationResult {
                    _ = succeeded.add(c, ());
                } else {
                    _ = failed.add(c, ());
                }
            } else {
                _ = succeeded.add(c, ());
            }
        }
        return [succeeded, failed];
    }

    // evalSemanticContext looks through a list of predicate/alt pairs, returning alts for the
    // pairs that win. A [SemanticContextNone] predicate indicates an alt containing an
    // un-predicated runtimeConfig which behaves as "always true." If !complete
    // then we stop at the first predicate that evaluates to true. This
    // includes pairs with nil predicates.
    //
    //goland:noinspection GoBoolExpressions
    function evalSemanticContext(PredPrediction[] predPredictions, ParserRuleContext? outerContext, boolean complete) returns BitSet {
        BitSet predictions = newBitSet();
        foreach int i in 0 ..< predPredictions.length() {
            PredPrediction pair = predPredictions[i];
            if pair.pred === SemanticContextNone {
                predictions.add(pair.alt);
                if !complete {
                    break;
                }
                continue;
            }

            boolean predicateEvaluationResult = (<SemanticContext>pair.pred).evaluate(<Parser>self.parser, outerContext);
            if runtimeConfig.parserATNSimulatorDebug || runtimeConfig.parserATNSimulatorDFADebug {
                io:println("eval pred " + pair.toString() + "=" + predicateEvaluationResult.toString());
            }
            if predicateEvaluationResult {
                if runtimeConfig.parserATNSimulatorDebug || runtimeConfig.parserATNSimulatorDFADebug {
                    io:println("PREDICT " + pair.alt.toString());
                }
                predictions.add(pair.alt);
                if !complete {
                    break;
                }
            }
        }
        return predictions;
    }

    function closure(ATNConfig config, ATNConfigSet configs, ClosureBusy closureBusy, boolean collectPredicates, boolean fullCtx, boolean treatEOFAsEpsilon) {
        int initialDepth = 0;
        // K125: Java's recursive algorithm. Go: p.closureCheckingStopState(...), the iterative
        // version below, which doesn't decrement the depth on a rule return.
        self.closureCheckingStopStateRecursive(config, configs, closureBusy, collectPredicates,
                fullCtx, initialDepth, treatEOFAsEpsilon);
    }

    // closureCheckingStopState is Go's iterative version. K125: nothing calls it; closure,
    // closureWork and closureCheckingStopStateRecursive call the recursive version.
    function closureCheckingStopState(ATNConfig config, ATNConfigSet configs, ClosureBusy closureBusy, boolean collectPredicates, boolean fullCtx, int depth, boolean treatEOFAsEpsilon) {
        if runtimeConfig.parserATNSimulatorTraceATNSim {
            io:println("closure(" + config.toString() + ")");
        }

        ATNConfig[] stack = [];
        // Go: visited := make(map[*ATNConfig]bool), an identity set: a list compared with ===.
        ATNConfig[] visited = [];

        stack.push(config);

        while stack.length() > 0 {
            // Go: currConfig := stack[len(stack)-1]; stack = stack[:len(stack)-1]
            ATNConfig currConfig = stack.pop();

            if visited.some(v => v === currConfig) {
                continue;
            }
            visited.push(currConfig);

            if currConfig.getState() is RuleStopState {
                // We hit rule end. If we have context info, use it
                // run thru all possible stack tops in ctx
                if !(<PredictionContext>currConfig.getContext()).isEmpty() {
                    foreach int i in 0 ..< (<PredictionContext>currConfig.getContext()).length() {
                        if (<PredictionContext>currConfig.getContext()).getReturnState(i) == BasePredictionContextEmptyReturnState {
                            if fullCtx {
                                ATNConfig nb = newATNConfig1(currConfig, currConfig.getState(), BasePredictionContextEMPTY);
                                _ = configs.add(nb, self.mergeCache);
                                continue;
                            } else {
                                // we have no context info, just chase follow links (if greedy)
                                if runtimeConfig.parserATNSimulatorDebug {
                                    io:println("FALLING off rule " + self.getRuleName((<ATNState>currConfig.getState()).getRuleIndex()));
                                }
                                self.closureWork(currConfig, configs, closureBusy, collectPredicates, fullCtx, depth, treatEOFAsEpsilon);
                            }
                            continue;
                        }
                        ATNState? returnState = (<ATN>self.base.atn).states[(<PredictionContext>currConfig.getContext()).getReturnState(i)];
                        PredictionContext? newContext = (<PredictionContext>currConfig.getContext()).getParent(i); // "pop" return state

                        ATNConfig c = newATNConfig5(returnState, currConfig.getAlt(), newContext, currConfig.getSemanticContext());
                        // While we have context to pop back from, we may have
                        // gotten that context AFTER having falling off a rule.
                        // Make sure we track that we are now out of context.
                        c.setReachesIntoOuterContext(currConfig.getReachesIntoOuterContext());
                        // K129: propagate precedenceFilterSuppressed too (Java packs it into
                        // reachesIntoOuterContext, ParserATNSimulator.java:1477-1480).
                        c.setPrecedenceFilterSuppressed(currConfig.getPrecedenceFilterSuppressed());

                        stack.push(c);
                    }
                    continue;
                } else if fullCtx {
                    // reached end of start rule
                    _ = configs.add(currConfig, self.mergeCache);
                    continue;
                } else {
                    // else if we have no context info, just chase follow links (if greedy)
                    if runtimeConfig.parserATNSimulatorDebug {
                        io:println("FALLING off rule " + self.getRuleName((<ATNState>currConfig.getState()).getRuleIndex()));
                    }
                }
            }

            self.closureWork(currConfig, configs, closureBusy, collectPredicates, fullCtx, depth, treatEOFAsEpsilon);
        }
    }

    //goland:noinspection GoBoolExpressions
    function closureCheckingStopStateRecursive(ATNConfig config, ATNConfigSet configs, ClosureBusy closureBusy, boolean collectPredicates, boolean fullCtx, int depth, boolean treatEOFAsEpsilon) {
        if runtimeConfig.parserATNSimulatorTraceATNSim {
            io:println("closure(" + config.toString() + ")");
        }

        if config.getState() is RuleStopState {
            // We hit rule end. If we have context info, use it
            // run thru all possible stack tops in ctx
            if !(<PredictionContext>config.getContext()).isEmpty() {
                foreach int i in 0 ..< (<PredictionContext>config.getContext()).length() {
                    if (<PredictionContext>config.getContext()).getReturnState(i) == BasePredictionContextEmptyReturnState {
                        if fullCtx {
                            ATNConfig nb = newATNConfig1(config, config.getState(), BasePredictionContextEMPTY);
                            _ = configs.add(nb, self.mergeCache);
                            continue;
                        } else {
                            // we have no context info, just chase follow links (if greedy)
                            if runtimeConfig.parserATNSimulatorDebug {
                                io:println("FALLING off rule " + self.getRuleName((<ATNState>config.getState()).getRuleIndex()));
                            }
                            self.closureWork(config, configs, closureBusy, collectPredicates, fullCtx, depth, treatEOFAsEpsilon);
                        }
                        continue;
                    }
                    ATNState? returnState = (<ATN>self.base.atn).states[(<PredictionContext>config.getContext()).getReturnState(i)];
                    PredictionContext? newContext = (<PredictionContext>config.getContext()).getParent(i); // "pop" return state

                    ATNConfig c = newATNConfig5(returnState, config.getAlt(), newContext, config.getSemanticContext());
                    // While we have context to pop back from, we may have
                    // gotten that context AFTER having falling off a rule.
                    // Make sure we track that we are now out of context.
                    c.setReachesIntoOuterContext(config.getReachesIntoOuterContext());
                    // K129: propagate precedenceFilterSuppressed too (Java packs it into
                    // reachesIntoOuterContext, ParserATNSimulator.java:1477-1480).
                    c.setPrecedenceFilterSuppressed(config.getPrecedenceFilterSuppressed());
                    // K125: Go: p.closureCheckingStopState(c, ..., depth-1, ...)
                    self.closureCheckingStopStateRecursive(c, configs, closureBusy, collectPredicates, fullCtx, depth - 1, treatEOFAsEpsilon);
                }
                return;
            } else if fullCtx {
                // reached end of start rule
                _ = configs.add(config, self.mergeCache);
                return;
            } else {
                // else if we have no context info, just chase follow links (if greedy)
                if runtimeConfig.parserATNSimulatorDebug {
                    io:println("FALLING off rule " + self.getRuleName((<ATNState>config.getState()).getRuleIndex()));
                }
            }
        }
        self.closureWork(config, configs, closureBusy, collectPredicates, fullCtx, depth, treatEOFAsEpsilon);
    }

    // Do the actual work of walking epsilon edges
    //
    //goland:noinspection GoBoolExpressions
    function closureWork(ATNConfig config, ATNConfigSet configs, ClosureBusy closureBusy, boolean collectPredicates, boolean fullCtx, int depth, boolean treatEOFAsEpsilon) {
        ATNState state = <ATNState>config.getState();
        // optimization
        if !state.getEpsilonOnlyTransitions() {
            _ = configs.add(config, self.mergeCache);
            // make sure to not return here, because EOF transitions can act as
            // both epsilon transitions and non-epsilon transitions.
        }
        foreach int i in 0 ..< state.getTransitions().length() {
            if i == 0 && self.canDropLoopEntryEdgeInLeftRecursiveRule(config) {
                continue;
            }

            Transition t = state.getTransitions()[i];
            boolean ok = t is ActionTransition;
            boolean continueCollecting = collectPredicates && !ok;
            ATNConfig? c = self.getEpsilonTarget(config, t, continueCollecting, depth == 0, fullCtx, treatEOFAsEpsilon);
            if c !is () {
                int newDepth = depth;

                if config.getState() is RuleStopState {
                    // target fell off end of rule mark resulting c as having dipped into outer context
                    // We can't get here if incoming config was rule stop and we had context
                    // track how far we dip into outer context.  Might
                    // come in handy and we avoid evaluating context dependent
                    // preds if this is > 0.

                    DFA? dfa = self.dfa;
                    if dfa !is () && dfa.getPrecedenceDfa() {
                        if (<EpsilonTransition>t).outermostPrecedenceReturn == (<DecisionState>dfa.atnStartState).getRuleIndex() {
                            c.setPrecedenceFilterSuppressed(true);
                        }
                    }

                    c.setReachesIntoOuterContext(c.getReachesIntoOuterContext() + 1);

                    var [_, present] = closureBusy.put(c);
                    if present {
                        // avoid infinite recursion for right-recursive rules
                        continue;
                    }

                    configs.dipsIntoOuterContext = true; // TODO: can remove? only care when we add to set per middle of this method
                    newDepth -= 1;
                    if runtimeConfig.parserATNSimulatorDebug {
                        io:println("dips into outer ctx: " + c.toString());
                    }
                } else {

                    if !t.getIsEpsilon() {
                        var [_, present] = closureBusy.put(c);
                        if present {
                            // avoid infinite recursion for EOF* and EOF+
                            continue;
                        }
                    }
                    if t is RuleTransition {
                        // latch when newDepth goes negative - once we step out of the entry context we can't return
                        if newDepth >= 0 {
                            newDepth += 1;
                        }
                    }
                }
                // K125: Go: p.closureCheckingStopState(c, ...)
                self.closureCheckingStopStateRecursive(c, configs, closureBusy, continueCollecting, fullCtx, newDepth, treatEOFAsEpsilon);
            }
        }
    }

    //goland:noinspection GoBoolExpressions
    function canDropLoopEntryEdgeInLeftRecursiveRule(ATNConfig config) returns boolean {
        // K35: lRLoopEntryBranchOpt is also off when TURN_OFF_LR_LOOP_ENTRY_BRANCH_OPT is "true"
        // (configuration.bal).
        if !runtimeConfig.lRLoopEntryBranchOpt {
            return false;
        }

        ATNState _p = <ATNState>config.getState();

        // First check to see if we are in StarLoopEntryState generated during
        // left-recursion elimination. For efficiency, also check if
        // the context has an empty stack case. If so, it would mean
        // global FOLLOW so we can't perform optimization
        if _p.getStateType() != ATNStateStarLoopEntry {
            return false;
        }
        // Go: startLoop, ok := _p.(*StarLoopEntryState); if !ok { return false }
        if _p !is StarLoopEntryState {
            return false;
        }
        StarLoopEntryState startLoop = _p;
        if !startLoop.precedenceRuleDecision ||
            (<PredictionContext>config.getContext()).isEmpty() ||
            (<PredictionContext>config.getContext()).hasEmptyPath() {
            return false;
        }

        // Require all return states to return back to the same rule
        // that p is in.
        int numCtxs = (<PredictionContext>config.getContext()).length();
        foreach int i in 0 ..< numCtxs {
            ATNState returnState = <ATNState>(<ATN>self.base.atn).states[(<PredictionContext>config.getContext()).getReturnState(i)];
            if returnState.getRuleIndex() != _p.getRuleIndex() {
                return false;
            }
        }
        ATNState x = <ATNState>_p.getTransitions()[0].getTarget();
        BlockStartState decisionStartState = <BlockStartState>x;
        int blockEndStateNum = (<ATNState>decisionStartState.getEndState()).getStateNumber();
        BlockEndState blockEndState = <BlockEndState>(<ATN>self.base.atn).states[blockEndStateNum];

        // Verify that the top of each stack context leads to loop entry/exit
        // state through epsilon edges and w/o leaving rule.

        foreach int i in 0 ..< numCtxs { // for each stack context
            int returnStateNumber = (<PredictionContext>config.getContext()).getReturnState(i);
            ATNState returnState = <ATNState>(<ATN>self.base.atn).states[returnStateNumber];

            // all states must have single outgoing epsilon edge
            if returnState.getTransitions().length() != 1 || !returnState.getTransitions()[0].getIsEpsilon() {
                return false;
            }

            // Look for prefix op case like 'not expr', (' type ')' expr
            ATNState returnStateTarget = <ATNState>returnState.getTransitions()[0].getTarget();
            if returnState.getStateType() == ATNStateBlockEnd && returnStateTarget === _p {
                continue;
            }

            // Look for 'expr op expr' or case where expr's return state is block end
            // of (...)* internal block; the block end points to loop back
            // which points to p but we don't need to check that
            if returnState === blockEndState {
                continue;
            }

            // Look for ternary expr ? expr : expr. The return state points at block end,
            // which points at loop entry state
            if returnStateTarget === blockEndState {
                continue;
            }

            // Look for complex prefix 'between expr and expr' case where 2nd expr's
            // return state points at block end state of (...)* internal block
            if returnStateTarget.getStateType() == ATNStateBlockEnd &&
                returnStateTarget.getTransitions().length() == 1 &&
                returnStateTarget.getTransitions()[0].getIsEpsilon() &&
                returnStateTarget.getTransitions()[0].getTarget() === _p {
                continue;
            }

            // anything else ain't conforming
            return false;
        }

        return true;
    }

    function getRuleName(int index) returns string {
        Parser? parser = self.parser;
        if parser !is () && index >= 0 {
            return (<string[]>parser.getRuleNames())[index];
        }
        string[] sb = [];
        // sb.Grow(32) has no equivalent.

        sb.push("<rule ");
        sb.push(index.toString());
        sb.push(">");
        return string:'join("", ...sb);
    }

    function getEpsilonTarget(ATNConfig config, Transition t, boolean collectPredicates, boolean inContext, boolean fullCtx, boolean treatEOFAsEpsilon) returns ATNConfig? {

        match t.getSerializationType() {
            TransitionRULE => {
                return self.ruleTransition(config, <RuleTransition>t);
            }
            TransitionPRECEDENCE => {
                return self.precedenceTransition(config, <PrecedencePredicateTransition>t, collectPredicates, inContext, fullCtx);
            }
            TransitionPREDICATE => {
                return self.predTransition(config, <PredicateTransition>t, collectPredicates, inContext, fullCtx);
            }
            TransitionACTION => {
                return self.actionTransition(config, <ActionTransition>t);
            }
            TransitionEPSILON => {
                return newATNConfig4(config, t.getTarget());
            }
            TransitionATOM|TransitionRANGE|TransitionSET => {
                // EOF transitions act like epsilon transitions after the first EOF
                // transition is traversed
                if treatEOFAsEpsilon {
                    if t.matches(TokenEOF, 0, 1) {
                        return newATNConfig4(config, t.getTarget());
                    }
                }
                return ();
            }
            _ => {
                return ();
            }
        }
    }

    //goland:noinspection GoBoolExpressions
    function actionTransition(ATNConfig config, ActionTransition t) returns ATNConfig {
        if runtimeConfig.parserATNSimulatorDebug {
            io:println("ACTION edge " + t.ruleIndex.toString() + ":" + t.actionIndex.toString());
        }
        return newATNConfig4(config, t.getTarget());
    }

    //goland:noinspection GoBoolExpressions
    function precedenceTransition(ATNConfig config,
            PrecedencePredicateTransition pt, boolean collectPredicates, boolean inContext, boolean fullCtx) returns ATNConfig? {

        if runtimeConfig.parserATNSimulatorDebug {
            io:println("PRED (collectPredicates=" + collectPredicates.toString() + ") " +
                    pt.precedence.toString() + ">=_p, ctx dependent=true");
            Parser? parser = self.parser;
            if parser !is () {
                io:println("context surrounding pred is " + sprint(parser.getRuleInvocationStack(())));
            }
        }
        ATNConfig? c = ();
        if collectPredicates && inContext {
            if fullCtx {
                // In full context mode, we can evaluate predicates on-the-fly
                // during closure, which dramatically reduces the size of
                // the runtimeConfig sets. It also obviates the need to test predicates
                // later during conflict resolution.
                TokenStream input = <TokenStream>self.input;
                int currentPosition = input.index();
                input.seek(self.startIndex);
                boolean predSucceeds = pt.getPredicate().evaluate(<Parser>self.parser, self.outerContext);
                input.seek(currentPosition);
                if predSucceeds {
                    c = newATNConfig4(config, pt.getTarget()); // no pred context
                }
            } else {
                SemanticContext? newSemCtx = semanticContextandContext(config.getSemanticContext(), pt.getPredicate());
                c = newATNConfig3(config, pt.getTarget(), newSemCtx);
            }
        } else {
            c = newATNConfig4(config, pt.getTarget());
        }
        if runtimeConfig.parserATNSimulatorDebug {
            io:println("runtimeConfig from pred transition=" + (<ATNConfig>c).toString());
        }
        return c;
    }

    //goland:noinspection GoBoolExpressions
    function predTransition(ATNConfig config, PredicateTransition pt, boolean collectPredicates, boolean inContext, boolean fullCtx) returns ATNConfig? {

        if runtimeConfig.parserATNSimulatorDebug {
            io:println("PRED (collectPredicates=" + collectPredicates.toString() + ") " + pt.ruleIndex.toString() +
                    ":" + pt.predIndex.toString() + ", ctx dependent=" + pt.isCtxDependent.toString());
            Parser? parser = self.parser;
            if parser !is () {
                io:println("context surrounding pred is " + sprint(parser.getRuleInvocationStack(())));
            }
        }
        ATNConfig? c = ();
        if collectPredicates && (!pt.isCtxDependent || inContext) {
            if fullCtx {
                // In full context mode, we can evaluate predicates on-the-fly
                // during closure, which dramatically reduces the size of
                // the config sets. It also obviates the need to test predicates
                // later during conflict resolution.
                TokenStream input = <TokenStream>self.input;
                int currentPosition = input.index();
                input.seek(self.startIndex);
                boolean predSucceeds = pt.getPredicate().evaluate(<Parser>self.parser, self.outerContext);
                input.seek(currentPosition);
                if predSucceeds {
                    c = newATNConfig4(config, pt.getTarget()); // no pred context
                }
            } else {
                SemanticContext? newSemCtx = semanticContextandContext(config.getSemanticContext(), pt.getPredicate());
                c = newATNConfig3(config, pt.getTarget(), newSemCtx);
            }
        } else {
            c = newATNConfig4(config, pt.getTarget());
        }
        if runtimeConfig.parserATNSimulatorDebug {
            io:println("config from pred transition=" + (<ATNConfig>c).toString());
        }
        return c;
    }

    //goland:noinspection GoBoolExpressions
    function ruleTransition(ATNConfig config, RuleTransition t) returns ATNConfig {
        if runtimeConfig.parserATNSimulatorDebug {
            io:println("CALL rule " + self.getRuleName((<ATNState>t.getTarget()).getRuleIndex()) + ", ctx=" + (<PredictionContext>config.getContext()).toString());
        }
        ATNState? returnState = t.followState;
        PredictionContext newContext = singletonBasePredictionContextCreate(config.getContext(), (<ATNState>returnState).getStateNumber());
        return newATNConfig1(config, t.getTarget(), newContext);
    }

    function getConflictingAlts(ATNConfigSet configs) returns BitSet {
        BitSet[] altsets = predictionModegetConflictingAltSubsets(configs);
        return predictionModeGetAlts(altsets);
    }

    // getConflictingAltsOrUniqueAlt Sam pointed out a problem with the previous definition, v3, of
    // ambiguous states. If we have another state associated with conflicting
    // alternatives, we should keep going. For example, the following grammar
    //
    //	s : (ID | ID ID?) ;
    //
    // When the [ATN] simulation reaches the state before ;, it has a [DFA]
    // state that looks like:
    //
    //	[12|1|[], 6|2|[], 12|2|[]].
    //
    // Naturally
    //
    //	12|1|[] and 12|2|[]
    //
    // conflict, but we cannot stop processing this node
    // because alternative to has another way to continue, via
    //
    //	[6|2|[]].
    //
    // The key is that we have a single state that has config's only associated
    // with a single alternative, 2, and crucially the state transitions
    // among the configurations are all non-epsilon transitions. That means
    // we don't consider any conflicts that include alternative 2. So, we
    // ignore the conflict between alts 1 and 2. We ignore a set of
    // conflicting alts when there is an intersection with an alternative
    // associated with a single alt state in the state config-list map.
    //
    // It's also the case that we might have two conflicting configurations but
    // also a 3rd non-conflicting configuration for a different alternative:
    //
    //	[1|1|[], 1|2|[], 8|3|[]].
    //
    // This can come about from grammar:
    //
    //	a : A | A | A B
    //
    // After Matching input A, we reach the stop state for rule A, state 1.
    // State 8 is the state right before B. Clearly alternatives 1 and 2
    // conflict and no amount of further lookahead will separate the two.
    // However, alternative 3 will be able to continue, so we do not
    // stop working on this state.
    //
    // In the previous example, we're concerned
    // with states associated with the conflicting alternatives. Here alt
    // 3 is not associated with the conflicting configs, but since we can continue
    // looking for input reasonably, I don't declare the state done. We
    // ignore a set of conflicting alts when we have an alternative
    // that we still need to pursue.
    function getConflictingAltsOrUniqueAlt(ATNConfigSet configs) returns BitSet? {
        BitSet? conflictingAlts;
        if configs.uniqueAlt != ATNInvalidAltNumber {
            BitSet unique = newBitSet();
            unique.add(configs.uniqueAlt);
            conflictingAlts = unique;
        } else {
            conflictingAlts = configs.conflictingAlts;
        }
        return conflictingAlts;
    }

    public function getTokenName(int t) returns string {
        if t == TokenEOF {
            return "EOF";
        }

        // K25: Java's vocabulary.getDisplayName(t) (the literal name, else the symbolic name,
        // else the number; "" stands for Java's null), and the number alone when that is the
        // display name. Go:
        // if p.parser != nil && p.parser.GetLiteralNames() != nil && t < len(p.parser.GetLiteralNames()) {
        //     return p.parser.GetLiteralNames()[t] + "<" + strconv.Itoa(t) + ">"
        // }
        // if p.parser != nil && p.parser.GetLiteralNames() != nil && t < len(p.parser.GetSymbolicNames()) {
        //     return p.parser.GetSymbolicNames()[t] + "<" + strconv.Itoa(t) + ">"
        // }
        string displayName = t.toString();
        Parser? parser = self.parser;
        if parser !is () {
            string[]? literalNames = parser.getLiteralNames();
            string[]? symbolicNames = parser.getSymbolicNames();
            if literalNames !is () && t >= 0 && t < literalNames.length() && literalNames[t] != "" {
                displayName = literalNames[t];
            } else if symbolicNames !is () && t >= 0 && t < symbolicNames.length() && symbolicNames[t] != "" {
                displayName = symbolicNames[t];
            }
        }
        if displayName == t.toString() {
            return displayName;
        }

        return displayName + "<" + t.toString() + ">";
    }

    function getLookaheadName(TokenStream input) returns string {
        return self.getTokenName(input.LA(1));
    }

    // Used for debugging in [AdaptivePredict] around [execATN], but I cut
    // it out for clarity now that alg. works well. We can leave this
    // "dead" code for a bit.
    function dumpDeadEndConfigs(NoViableAltException _p1) {

        panic error("Not implemented");

        //    fmt.Println("dead end configs: ")
        //    var decs = nvae.deadEndConfigs
        //
        //    for i:=0; i<len(decs); i++ {
        //
        //    	c := decs[i]
        //        var trans = "no edges"
        //        if (len(c.state.GetTransitions())>0) {
        //            var t = c.state.GetTransitions()[0]
        //            if t2, ok := t.(*AtomTransition); ok {
        //                trans = "Atom "+ p.GetTokenName(t2.label)
        //            } else if t3, ok := t.(SetTransition); ok {
        //                _, ok := t.(*NotSetTransition)
        //
        //                var s string
        //                if (ok){
        //                    s = "~"
        //                }
        //
        //                trans = s + "Set " + t3.set
        //            }
        //        }
        //        fmt.Errorf(c.String(p.parser, true) + ":" + trans)
        //    }
    }

    function noViableAlt(TokenStream input, ParserRuleContext? outerContext, ATNConfigSet configs, int startIndex) returns NoViableAltException {
        return newNoViableAltException(<Parser>self.parser, input, input.get(startIndex), input.LT(1), configs, outerContext);
    }

    function getUniqueAlt(ATNConfigSet configs) returns int {
        int alt = ATNInvalidAltNumber;
        foreach ATNConfig c in configs.configs {
            if alt == ATNInvalidAltNumber {
                alt = c.getAlt(); // found first alt
            } else if c.getAlt() != alt {
                return ATNInvalidAltNumber;
            }
        }
        return alt;
    }

    // Add an edge to the DFA, if possible. This method calls
    // {@link //addDFAState} to ensure the {@code to} state is present in the
    // DFA. If {@code from} is {@code nil}, or if {@code t} is outside the
    // range of edges that can be represented in the DFA tables, p method
    // returns without adding the edge to the DFA.
    //
    // <p>If {@code to} is {@code nil}, p method returns {@code nil}.
    // Otherwise, p method returns the {@link DFAState} returned by calling
    // {@link //addDFAState} for the {@code to} state.</p>
    //
    // @param dfa The DFA
    // @param from The source state for the edge
    // @param t The input symbol
    // @param to The target state for the edge
    //
    // @return If {@code to} is {@code nil}, p method returns {@code nil}
    // otherwise p method returns the result of calling {@link //addDFAState}
    // on {@code to}
    //
    //goland:noinspection GoBoolExpressions
    function addDFAEdge(DFA dfa, DFAState? 'from, int t, DFAState? to0) returns DFAState? {
        DFAState? to = to0;
        if runtimeConfig.parserATNSimulatorDebug {
            io:println("EDGE " + (<DFAState>'from).toString() + " -> " + (<DFAState>to).toString() + " upon " + self.getTokenName(t));
        }
        if to is () {
            return ();
        }
        // Go: p.atn.stateMu.Lock() ... p.atn.stateMu.Unlock(); addDFAState holds the DFA's lock,
        // as Java's synchronized (dfa.states) (lock decision).
        to = self.addDFAState(dfa, to); // used existing if possible not incoming
        if 'from is () || t < -1 || t > (<ATN>self.base.atn).maxTokenType {
            return to;
        }
        // Go: p.atn.edgeMu.Lock(); if from.getEdges() == nil { from.setEdges(make([]*DFAState,
        // p.atn.maxTokenType+1+1)) }; from.setIthEdge(t+1, to); p.atn.edgeMu.Unlock(). Java's
        // synchronized (from): from's locked method (lock decision, D189).
        'from.setEdgeLocked(t + 1, to, (<ATN>self.base.atn).maxTokenType + 1 + 1); // connect

        if runtimeConfig.parserATNSimulatorDebug {
            string[]? names = ();
            Parser? parser = self.parser;
            if parser !is () {
                names = parser.getLiteralNames();
            }

            io:println("DFA=\n" + dfa.toString(names, ()));
        }
        return to;
    }

    // addDFAState adds state D to the [DFA] if it is not already present, and returns
    // the actual instance stored in the [DFA]. If a state equivalent to D
    // is already in the [DFA], the existing state is returned. Otherwise, this
    // method returns D after adding it to the [DFA].
    //
    // If D is [ATNSimulatorError], this method returns [ATNSimulatorError] and
    // does not change the DFA.
    //
    //goland:noinspection GoBoolExpressions
    function addDFAState(DFA dfa, DFAState d) returns DFAState {
        if d === ATNSimulatorError {
            return d;
        }

        // Go's lookup, numbering, optimizeConfigs and Put, which Go's callers guard with
        // atn.stateMu and Java with synchronized (dfa.states), are the DFA's locked method
        // (lock decision); the trace lines are printed here, after it.
        var [existing, present] = dfa.addParserDFAState(d, self.base);
        if present {
            if runtimeConfig.parserATNSimulatorTraceATNSim {
                io:print("addDFAState " + d.toString() + " exists");
            }
            return existing;
        }

        // The state will be added if not already there or we will be given back the existing state struct
        // if it is present.
        //

        if runtimeConfig.parserATNSimulatorTraceATNSim {
            io:println("addDFAState new " + d.toString());
        }

        return d;
    }

    //goland:noinspection GoBoolExpressions
    public function reportAttemptingFullContext(DFA dfa, BitSet? conflictingAlts, ATNConfigSet configs, int startIndex, int stopIndex) {
        if runtimeConfig.parserATNSimulatorDebug || runtimeConfig.parserATNSimulatorRetryDebug {
            Interval interval = newInterval(startIndex, stopIndex + 1);
            io:println("ReportAttemptingFullContext decision=" + dfa.decision.toString() + ":" + configs.toString() +
                    ", input=" + (<TokenStream>(<Parser>self.parser).getTokenStream()).getTextFromInterval(interval));
        }
        Parser? parser = self.parser;
        if parser !is () {
            parser.getErrorListenerDispatch().reportAttemptingFullContext(parser, dfa, startIndex, stopIndex, conflictingAlts, configs);
        }
    }

    //goland:noinspection GoBoolExpressions
    public function reportContextSensitivity(DFA dfa, int prediction, ATNConfigSet configs, int startIndex, int stopIndex) {
        if runtimeConfig.parserATNSimulatorDebug || runtimeConfig.parserATNSimulatorRetryDebug {
            Interval interval = newInterval(startIndex, stopIndex + 1);
            io:println("ReportContextSensitivity decision=" + dfa.decision.toString() + ":" + configs.toString() +
                    ", input=" + (<TokenStream>(<Parser>self.parser).getTokenStream()).getTextFromInterval(interval));
        }
        Parser? parser = self.parser;
        if parser !is () {
            parser.getErrorListenerDispatch().reportContextSensitivity(parser, dfa, startIndex, stopIndex, prediction, configs);
        }
    }

    // ReportAmbiguity reports and ambiguity in the parse, which shows that the parser will explore a different route.
    //
    // If context-sensitive parsing, we know it's an ambiguity not a conflict or error, but we can report it to the developer
    // so that they can see that this is happening and can take action if they want to.
    //
    //goland:noinspection GoBoolExpressions
    public function reportAmbiguity(DFA dfa, DFAState _p1, int startIndex, int stopIndex,
            boolean exact, BitSet ambigAlts, ATNConfigSet configs) {
        if runtimeConfig.parserATNSimulatorDebug || runtimeConfig.parserATNSimulatorRetryDebug {
            Interval interval = newInterval(startIndex, stopIndex + 1);
            io:println("ReportAmbiguity " + ambigAlts.toString() + ":" + configs.toString() +
                    ", input=" + (<TokenStream>(<Parser>self.parser).getTokenStream()).getTextFromInterval(interval));
        }
        Parser? parser = self.parser;
        if parser !is () {
            parser.getErrorListenerDispatch().reportAmbiguity(parser, dfa, startIndex, stopIndex, exact, ambigAlts, configs);
        }
    }
}

public class ATNConfigSetPair {
    ATNConfigSet? item0 = ();
    ATNConfigSet? item1 = ();
}

//goland:noinspection GoUnusedExportedFunction
public function newParserATNSimulator(Parser? parser, ATN? atn, DFA[] decisionToDFA, PredictionContextCache? sharedContextCache) returns ParserATNSimulator {

    ParserATNSimulator p = new;
    BaseATNSimulator b = new;
    b.atn = atn;
    b.sharedContextCache_ = sharedContextCache;
    p.base = b;

    p.parser = parser;
    p.base.decisionToDFA_ = decisionToDFA;
    // SLL, LL, or LL + exact ambig detection?//
    p.predictionMode = PredictionModeLL;
    // LAME globals to avoid parameters!!!!! I need these down deep in predTransition
    p.input = ();
    p.startIndex = 0;
    p.outerContext = ();
    p.dfa = ();
    // Each prediction operation uses a cache for merge of prediction contexts.
    // Don't keep around as it wastes huge amounts of memory. [JPCMap]
    // isn't Synchronized, but we're ok since two threads shouldn't reuse same
    // parser/atn-simulator object because it can only handle one input at a time.
    // This maps graphs a and b to merged result c. (a,b) -> c. We can avoid
    // the merge if we ever see a and b again.  Note that (b,a) -> c should
    // also be examined during cache lookup.
    //
    p.mergeCache = ();

    return p;
}
