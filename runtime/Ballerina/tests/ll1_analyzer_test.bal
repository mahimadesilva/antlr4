// Tests that LL1Analyzer computes Java's lookahead sets (K72: one push of the follow
// state), with and without contexts, stop states, wildcards, not-sets, predicates and
// recursion, and that ATN.nextTokens and getExpectedTokens (deferred from D89) give Java's
// results with the real analyzer (PORTING.md D118 to D120). The ATN is the one described
// in experiments/ref/Ll1Check.java, which printed the expected values (2026-12-03). The
// stop state after a rule call and state 17's decision were added after the review of
// files 22 to 30: Go's double push gives {2..3} for both look(st[2], st[3], ...) calls, and
// getDecisionLookahead(st[17]) is the only check that reaches LL1AnalyzerHitPred.

import ballerina/test;

function ll1State(ATN atn, ATNState s, int rule) returns ATNState {
    s.setRuleIndex(rule);
    atn.addState(s);
    return s;
}

function lookaheadText(IntervalSet?[]? sets) returns string {
    if sets is () {
        return "null";
    }
    string[] parts = [];
    foreach IntervalSet? s in sets {
        parts.push(s is () ? "null" : s.toString());
    }
    return "[" + string:'join(", ", ...parts) + "]";
}

function ll1Atn() returns [ATN, ATNState[]] {
    ATN atn = newATN(ATNTypeParser, 10);
    ATNState[] st = [];
    st.push(ll1State(atn, newRuleStartState(), 0));
    foreach int i in 1 ... 3 {
        st.push(ll1State(atn, newBasicState(), 0));
    }
    st.push(ll1State(atn, newRuleStopState(), 0));
    st.push(ll1State(atn, newRuleStartState(), 1));
    st.push(ll1State(atn, newBasicState(), 1));
    st.push(ll1State(atn, newBasicState(), 1));
    st.push(ll1State(atn, newRuleStopState(), 1));
    foreach int i in 9 ... 12 {
        st.push(ll1State(atn, newBasicState(), 0));
    }
    st.push(ll1State(atn, newRuleStartState(), 2));
    st.push(ll1State(atn, newBasicState(), 2));
    st.push(ll1State(atn, newBasicState(), 2));
    st.push(ll1State(atn, newRuleStopState(), 2));
    st.push(ll1State(atn, newBasicState(), 0));

    st[0].addTransition(newEpsilonTransition(st[1], -1), -1);
    st[1].addTransition(newEpsilonTransition(st[2], -1), -1);
    st[1].addTransition(newAtomTransition(st[2], 1), -1);
    st[2].addTransition(newRuleTransition(st[5], 1, 0, st[3]), -1);
    st[3].addTransition(newAtomTransition(st[4], 2), -1);
    st[9].addTransition(newWildcardTransition(st[4]), -1);
    IntervalSet notSet = newIntervalSet();
    notSet.addRange(1, 2);
    st[10].addTransition(newNotSetTransition(st[4], notSet), -1);
    st[11].addTransition(newPredicateTransition(st[12], 0, 0, false), -1);
    st[12].addTransition(newAtomTransition(st[4], 4), -1);
    st[5].addTransition(newEpsilonTransition(st[6], -1), -1);
    st[6].addTransition(newAtomTransition(st[7], 3), -1);
    st[6].addTransition(newEpsilonTransition(st[7], -1), -1);
    st[7].addTransition(newEpsilonTransition(st[8], -1), -1);
    st[8].addTransition(newEpsilonTransition(st[3], -1), -1);
    st[13].addTransition(newEpsilonTransition(st[14], -1), -1);
    st[14].addTransition(newRuleTransition(st[13], 2, 0, st[15]), -1);
    st[14].addTransition(newAtomTransition(st[15], 5), -1);
    st[15].addTransition(newEpsilonTransition(st[16], -1), -1);
    st[16].addTransition(newEpsilonTransition(st[15], -1), -1);
    st[17].addTransition(newEpsilonTransition(st[11], -1), -1);
    return [atn, st];
}

@test:Config {}
function ll1LookaheadMatchesJava() {
    var [atn, st] = ll1Atn();
    LL1Analyzer la = newLL1Analyzer(atn);
    test:assertEquals(la.look(st[1], (), ()).toString(), "{1..3}");
    test:assertEquals(la.look(st[2], (), ()).toString(), "{2..3}");
    test:assertEquals(la.look(st[3], (), ()).toString(), "2");
    test:assertEquals(la.look(st[4], (), ()).toString(), "-2");
    test:assertEquals(la.look(st[6], (), ()).toString(), "{-2, 3}");
    test:assertEquals(la.look(st[1], st[2], ()).toString(), "{-2, 1}");
    test:assertEquals(la.look(st[9], (), ()).toString(), "{1..10}");
    test:assertEquals(la.look(st[10], (), ()).toString(), "{3..10}");
    test:assertEquals(la.look(st[11], (), ()).toString(), "4");
    test:assertEquals(la.look(st[14], (), ()).toString(), "5");
    test:assertEquals(la.look(st[13], (), ()).toString(), "5");

    BaseParserRuleContext root = newBaseParserRuleContext((), -1);
    BaseParserRuleContext child = newBaseParserRuleContext(root, 2);
    test:assertEquals(la.look(st[6], (), child).toString(), "{2..3}");
    test:assertEquals(la.look(st[6], (), root).toString(), "{<EOF>, 3}");
    test:assertEquals(la.look(st[4], (), root).toString(), "<EOF>");
    test:assertEquals(la.look(st[3], st[4], root).toString(), "2");
    // K72: the stop state is reached after the rule call returns
    test:assertEquals(la.look(st[2], st[3], ()).toString(), "{-2, 3}");
    test:assertEquals(la.look(st[2], st[3], root).toString(), "{<EOF>, 3}");

    test:assertEquals(lookaheadText(la.getDecisionLookahead(st[1])), "[{2..3}, {2..3}]");
    test:assertEquals(lookaheadText(la.getDecisionLookahead(st[6])), "[2, 2]");
    test:assertEquals(lookaheadText(la.getDecisionLookahead(st[11])), "[4]");
    test:assertEquals(lookaheadText(la.getDecisionLookahead(st[14])), "[5, null]");
    // The alternative reaches the predicate, so LL1AnalyzerHitPred wipes it out
    test:assertEquals(lookaheadText(la.getDecisionLookahead(st[17])), "[null]");
    test:assertEquals(lookaheadText(la.getDecisionLookahead(())), "null");
}

// Deferred from D89 (atn.go, file 20): the next-token sets computed by the analyzer.
@test:Config {}
function nextTokensMatchJava() {
    var [atn, st] = ll1Atn();
    BaseParserRuleContext root = newBaseParserRuleContext((), -1);
    BaseParserRuleContext child = newBaseParserRuleContext(root, 2);
    test:assertEquals(atn.nextTokens(st[6], ()).toString(), "{-2, 3}");
    test:assertEquals(atn.nextTokens(st[6], child).toString(), "{2..3}");
    test:assertEquals(atn.getExpectedTokens(6, child).toString(), "{2..3}");
    test:assertEquals(atn.getExpectedTokens(6, ()).toString(), "{<EOF>, 3}");
    test:assertEquals(atn.getExpectedTokens(1, child).toString(), "{1..3}");
}
