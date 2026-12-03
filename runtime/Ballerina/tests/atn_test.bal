// Tests that ATN.getExpectedTokens (including K53's nil parent), addState,
// defineDecisionState, getDecisionState and removeState behave as Java's ATN does
// (PORTING.md D89). The next-token sets are cached on the states beforehand, so no
// LL1Analyzer (still a stub) runs. The expected values were printed by Java's ATN
// (experiments/ref/AtnCheck.java, 2026-12-03).

import ballerina/test;

function tokenSet(int... values) returns IntervalSet {
    IntervalSet s = newIntervalSet();
    foreach int v in values {
        s.addOne(v);
    }
    return s;
}

@test:Config {}
function getExpectedTokensMatchesJava() {
    ATN atn = newATN(ATNTypeParser, 10);
    BasicState s0 = newBasicState();
    BasicState s1 = newBasicState();
    BasicState s2 = newBasicState();
    RuleStartState ruleStart = newRuleStartState();
    atn.addState(s0);
    atn.addState(s1);
    atn.addState(s2);
    atn.addState(ruleStart);
    atn.addState(());
    test:assertEquals(atn.states.length(), 5);
    test:assertEquals(s2.getStateNumber(), 2);
    test:assertTrue(s2.getATN() === atn);
    s1.addTransition(newRuleTransition(ruleStart, 0, 0, s2), -1);

    s0.setNextTokenWithinRule(tokenSet(5, TokenEpsilon));
    s2.setNextTokenWithinRule(tokenSet(7, TokenEpsilon));

    BaseParserRuleContext root = newBaseParserRuleContext((), -1);
    BaseParserRuleContext child = newBaseParserRuleContext(root, 1);
    test:assertEquals(atn.getExpectedTokens(0, child).toString(), "{<EOF>, 5, 7}");
    test:assertEquals(atn.getExpectedTokens(0, ()).toString(), "{<EOF>, 5}");
    test:assertEquals(atn.getExpectedTokens(0, newBaseParserRuleContext((), 1)).toString(), "{<EOF>, 5, 7}");
    test:assertEquals(atn.getExpectedTokens(2, ()).toString(), "{<EOF>, 7}");

    s2.setNextTokenWithinRule(tokenSet(7));
    test:assertEquals(atn.getExpectedTokens(0, child).toString(), "{5, 7}");
    BasicState s5 = newBasicState();
    atn.addState(s5);
    IntervalSet s5Set = newIntervalSet();
    s5Set.addRange(3, 4);
    s5.setNextTokenWithinRule(s5Set);
    test:assertEquals(atn.getExpectedTokens(5, child).toString(), "{3..4}");
    IntervalSet|error bad = trap atn.getExpectedTokens(9, ());
    test:assertTrue(bad is error);
    if bad is error {
        test:assertEquals(bad.message(), "Invalid state number.");
    }

    PlusLoopbackState d0 = newPlusLoopbackState();
    StarLoopEntryState d1 = newStarLoopEntryState();
    test:assertEquals(atn.defineDecisionState(d0), 0);
    test:assertEquals(atn.defineDecisionState(d1), 1);
    test:assertTrue(atn.getDecisionState(1) === d1);
    test:assertTrue(newATN(ATNTypeLexer, 1).getDecisionState(0) is ());
    atn.removeState(s1);
    test:assertTrue(atn.states[1] is ());
}
