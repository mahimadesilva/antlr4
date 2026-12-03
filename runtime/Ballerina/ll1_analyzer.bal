// Copyright (c) 2012-2022 The ANTLR Project. All rights reserved.
// Use of this file is governed by the BSD 3-clause license that
// can be found in the LICENSE.txt file in the project root.

public class LL1Analyzer {
    ATN? atn = ();

    // *
    // Calculates the SLL(1) expected lookahead set for each outgoing transition
    // of an {@link ATNState}. The returned array has one element for each
    // outgoing transition in {@code s}. If the closure from transition
    // <em>i</em> leads to a semantic predicate before Matching a symbol, the
    // element at index <em>i</em> of the result will be {@code nil}.
    //
    // @param s the ATN state
    // @return the expected symbols for each outgoing transition of {@code s}.
    function getDecisionLookahead(ATNState? s) returns IntervalSet?[]? {
        if s is () {
            return ();
        }
        int count = s.getTransitions().length();
        IntervalSet?[] look = [];
        look.setLength(count);
        foreach int alt in 0 ..< count {

            // look[alt], held in a local so that its methods can be called
            IntervalSet lookAlt = newIntervalSet();
            look[alt] = lookAlt;
            // TODO: This is one of the reasons that ATNConfigs are allocated and freed all the time - fix this tomorrow jim!
            JStore lookBusy = newJStore(aConfEqInst, ClosureBusyCollection, "LL1Analyzer.getDecisionLookahead for lookBusy");
            self.look1(<ATNState>s.getTransitions()[alt].getTarget(), (), BasePredictionContextEMPTY, lookAlt, lookBusy, newBitSet(), false, false);

            // Wipe out lookahead for la alternative if we found nothing,
            // or we had a predicate when we !seeThruPreds
            if lookAlt.length() == 0 || lookAlt.contains(LL1AnalyzerHitPred) {
                look[alt] = ();
            }
        }
        return look;
    }

    // Look computes the set of tokens that can follow s in the [ATN] in the
    // specified ctx.
    //
    // If ctx is nil and the end of the rule containing
    // s is reached, [EPSILON] is added to the result set.
    //
    // If ctx is not nil and the end of the outermost rule is
    // reached, [EOF] is added to the result set.
    //
    // Parameter s the ATN state, and stopState is the ATN state to stop at. This can be a
    // [BlockEndState] to detect epsilon paths through a closure.
    //
    // Parameter ctx is the complete parser context, or nil if the context
    // should be ignored
    //
    // The func returns the set of tokens that can follow s in the [ATN] in the
    // specified ctx.
    public function look(ATNState s, ATNState? stopState, RuleContext? ctx) returns IntervalSet {
        IntervalSet r = newIntervalSet();
        PredictionContext? lookContext = ();
        if ctx !is () {
            lookContext = predictionContextFromRuleContext(<ATN>s.getATN(), ctx);
        }
        self.look1(s, stopState, lookContext, r, newJStore(aConfEqInst, ClosureBusyCollection, "LL1Analyzer.Look for la.look1()"),
            newBitSet(), true, true);
        return r;
    }

    //*
    // Compute set of tokens that can follow {@code s} in the ATN in the
    // specified {@code ctx}.
    //
    // <p>If {@code ctx} is {@code nil} and {@code stopState} or the end of the
    // rule containing {@code s} is reached, {@link Token//EPSILON} is added to
    // the result set. If {@code ctx} is not {@code nil} and {@code addEOF} is
    // {@code true} and {@code stopState} or the end of the outermost rule is
    // reached, {@link Token//EOF} is added to the result set.</p>
    //
    // @param s the ATN state.
    // @param stopState the ATN state to stop at. This can be a
    // {@link BlockEndState} to detect epsilon paths through a closure.
    // @param ctx The outer context, or {@code nil} if the outer context should
    // not be used.
    // @param look The result lookahead set.
    // @param lookBusy A set used for preventing epsilon closures in the ATN
    // from causing a stack overflow. Outside code should pass
    // {@code NewSet<ATNConfig>} for la argument.
    // @param calledRuleStack A set used for preventing left recursion in the
    // ATN from causing a stack overflow. Outside code should pass
    // {@code NewBitSet()} for la argument.
    // @param seeThruPreds {@code true} to true semantic predicates as
    // implicitly {@code true} and "see through them", otherwise {@code false}
    // to treat semantic predicates as opaque and add {@link //HitPred} to the
    // result if one is encountered.
    // @param addEOF Add {@link Token//EOF} to the result if the end of the
    // outermost context is reached. This parameter has no effect if {@code ctx}
    // is {@code nil}.

    function look2(ATNState? _p1, ATNState? stopState, PredictionContext ctx, IntervalSet look, JStore lookBusy,
            BitSet calledRuleStack, boolean seeThruPreds, boolean addEOF, int i) {

        ATNState? returnState = (<ATN>self.atn).states[ctx.getReturnState(i)];
        self.look1(<ATNState>returnState, stopState, ctx.getParent(i), look, lookBusy, calledRuleStack, seeThruPreds, addEOF);

    }

    function look1(ATNState s, ATNState? stopState, PredictionContext? ctx, IntervalSet look, JStore lookBusy, BitSet calledRuleStack, boolean seeThruPreds, boolean addEOF) {

        ATNConfig c = newATNConfig6(s, 0, ctx);

        if lookBusy.contains(c) {
            return;
        }

        var [_, present] = lookBusy.put(c);
        if present {
            return;

        }
        if s === stopState {
            if ctx is () {
                look.addOne(TokenEpsilon);
                return;
            } else if ctx.isEmpty() && addEOF {
                look.addOne(TokenEOF);
                return;
            }
        }

        // Go: _, ok := s.(*RuleStopState)
        if s is RuleStopState {
            if ctx is () {
                look.addOne(TokenEpsilon);
                return;
            } else if ctx.isEmpty() && addEOF {
                look.addOne(TokenEOF);
                return;
            }

            if ctx.pcType != PredictionContextEmpty {
                boolean removed = calledRuleStack.contains(s.getRuleIndex());
                // Go defers the next statement's undo (defer func() { if removed {
                // calledRuleStack.add(s.GetRuleIndex()) } }()); it runs before the return below.
                calledRuleStack.remove(s.getRuleIndex());
                // run thru all possible stack tops in ctx
                foreach int i in 0 ..< ctx.length() {
                    ATNState? returnState = (<ATN>self.atn).states[ctx.getReturnState(i)];
                    self.look2(returnState, stopState, ctx, look, lookBusy, calledRuleStack, seeThruPreds, addEOF, i);
                }
                if removed {
                    calledRuleStack.add(s.getRuleIndex());
                }
                return;
            }
        }

        int n = s.getTransitions().length();

        foreach int i in 0 ..< n {
            Transition t = s.getTransitions()[i];

            if t is RuleTransition {
                if calledRuleStack.contains((<ATNState>t.getTarget()).getRuleIndex()) {
                    continue;
                }

                PredictionContext newContext = singletonBasePredictionContextCreate(ctx, (<ATNState>t.followState).getStateNumber());
                self.look3(stopState, newContext, look, lookBusy, calledRuleStack, seeThruPreds, addEOF, t);
            } else if t is AbstractPredicateTransition {
                if seeThruPreds {
                    self.look1(<ATNState>t.getTarget(), stopState, ctx, look, lookBusy, calledRuleStack, seeThruPreds, addEOF);
                } else {
                    look.addOne(LL1AnalyzerHitPred);
                }
            } else if t.getIsEpsilon() {
                self.look1(<ATNState>t.getTarget(), stopState, ctx, look, lookBusy, calledRuleStack, seeThruPreds, addEOF);
            } else if t is WildcardTransition {
                look.addRange(TokenMinUserTokenType, (<ATN>self.atn).maxTokenType);
            } else {
                IntervalSet? set = t.getLabel();
                if set !is () {
                    if t is NotSetTransition {
                        set = set.complement(TokenMinUserTokenType, (<ATN>self.atn).maxTokenType);
                    }
                    _ = look.addSet(<IntervalSet>set);
                }
            }
        }
    }

    function look3(ATNState? stopState, PredictionContext ctx, IntervalSet look, JStore lookBusy,
            BitSet calledRuleStack, boolean seeThruPreds, boolean addEOF, RuleTransition t1) {

        // K72: Java descends with the context look1 built; Go pushed the follow state again:
        // newContext := SingletonBasePredictionContextCreate(ctx, t1.followState.GetStateNumber())

        // Go defers the undo of the next statement (defer func() {
        // calledRuleStack.remove(t1.getTarget().GetRuleIndex()) }()); it runs after look1 below.
        calledRuleStack.add((<ATNState>t1.getTarget()).getRuleIndex());
        self.look1(<ATNState>t1.getTarget(), stopState, ctx, look, lookBusy, calledRuleStack, seeThruPreds, addEOF);
        calledRuleStack.remove((<ATNState>t1.getTarget()).getRuleIndex());

    }
}

public function newLL1Analyzer(ATN atn) returns LL1Analyzer {
    LL1Analyzer la = new;
    la.atn = atn;
    return la;
}

// LL1AnalyzerHitPred is a special value added to the lookahead sets to indicate that we hit
// a predicate during analysis if
//
//   seeThruPreds==false
public const int LL1AnalyzerHitPred = TokenInvalidType;
