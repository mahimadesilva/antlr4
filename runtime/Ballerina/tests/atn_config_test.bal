// Tests that ATN configurations hash, print and compare as Java's ATNConfig and
// LexerATNConfig do, including lexer equality (K11, K61), the hash of a nil executor (Q8)
// and the non-greedy flag (PORTING.md D98 to D102). The semantic context is a predicate,
// since Java hashes its empty semantic context by identity (K56). Executors wait for
// lexer_action_executor.go (file 37). The expected values were printed by Java's classes
// (experiments/ref/AtnConfigCheck.java, 2026-12-03).

import ballerina/test;

function numberedState(int n) returns BasicState {
    BasicState s = newBasicState();
    s.setStateNumber(n);
    return s;
}

@test:Config {}
function parserConfigsMatchJava() {
    BasicState s3 = numberedState(3);
    BasicState s4 = numberedState(4);
    Predicate pred = newPredicate(1, 2, false);
    PredictionContext ctx = singletonBasePredictionContextCreate(BasePredictionContextEMPTY, 9);

    ATNConfig c1 = newATNConfig5(s3, 1, ctx, pred);
    test:assertEquals(c1.hash(), -1140642466);
    test:assertEquals(newATNConfig5(s3, 1, (), pred).hash(), -1162314056);
    test:assertEquals(c1.toString(), "(3,1,[9 $],{1:2}?)");
    test:assertEquals(newATNConfig6(s3, 2, ctx).toString(), "(3,2,[9 $])");
    test:assertEquals(newATNConfig6(s3, 2, ()).toString(), "(3,2)");
    ATNConfig up = newATNConfig4(c1, s4);
    up.setReachesIntoOuterContext(2);
    up.setPrecedenceFilterSuppressed(true);
    test:assertEquals(up.toString(), "(4,1,[9 $],{1:2}?,up=2)");
    test:assertEquals(up.getAlt(), 1);
    ATNConfig upCopy = newATNConfig1(up, s3, ctx);
    test:assertTrue(upCopy.getPrecedenceFilterSuppressed());
    test:assertEquals(upCopy.getReachesIntoOuterContext(), 2);

    test:assertTrue(c1.'equals(newATNConfig5(s3, 1, singletonBasePredictionContextCreate(BasePredictionContextEMPTY, 9), pred)));
    test:assertFalse(c1.'equals(newATNConfig5(s3, 2, ctx, pred)));
    test:assertFalse(c1.'equals(newATNConfig5(s4, 1, ctx, pred)));
    test:assertFalse(c1.'equals(newATNConfig5(s3, 1, BasePredictionContextEMPTY, pred)));
    test:assertTrue(newATNConfig5(s3, 1, (), pred).'equals(newATNConfig5(s3, 1, (), pred)));
    ATNConfig sup = newATNConfig5(s3, 1, ctx, pred);
    sup.setPrecedenceFilterSuppressed(true);
    test:assertFalse(c1.'equals(sup));
    test:assertFalse(c1.'equals(()));

    // K62 (Go kept): a nil semantic context panics
    ATNConfig|error noSemCtx = trap newATNConfig5(s3, 1, ctx, ());
    test:assertTrue(noSemCtx is error);
    if noSemCtx is error {
        test:assertEquals(noSemCtx.message(), "semanticContext cannot be nil");
    }
}

@test:Config {}
function lexerConfigsMatchJava() {
    BasicState s3 = numberedState(3);
    BasicState s4 = numberedState(4);
    StarLoopEntryState greedy = newStarLoopEntryState();
    greedy.setStateNumber(6);
    StarLoopEntryState nonGreedy = newStarLoopEntryState();
    nonGreedy.setStateNumber(7);
    nonGreedy.setNonGreedy(true);
    Predicate pred = newPredicate(1, 2, false);
    PredictionContext ctx = singletonBasePredictionContextCreate(BasePredictionContextEMPTY, 9);

    ATNConfig l1 = newLexerATNConfig6(s3, 1, ctx);
    l1.semanticContext = pred;
    test:assertEquals(l1.hash(), 2012788560); // Q8: a nil executor hashes as 0
    ATNConfig l2 = newLexerATNConfig1(s4, 1, ctx);
    l2.semanticContext = pred;
    test:assertFalse(l1.'equals(l2)); // K11: Go said true
    ATNConfig l3 = newLexerATNConfig6(s3, 1, ctx);
    l3.semanticContext = pred;
    test:assertTrue(l1.'equals(l3));
    ATNConfig p1 = newATNConfig5(s3, 1, ctx, pred);
    test:assertFalse(l1.'equals(p1)); // K61
    test:assertTrue(p1.'equals(l1));

    ATNConfig viaGreedy = newLexerATNConfig4(l1, greedy);
    ATNConfig viaNonGreedy = newLexerATNConfig4(l1, nonGreedy);
    test:assertFalse(viaGreedy.passedThroughNonGreedyDecision);
    test:assertTrue(viaNonGreedy.passedThroughNonGreedyDecision);
    test:assertTrue(newLexerATNConfig2(viaNonGreedy, s4, ctx).passedThroughNonGreedyDecision);
    test:assertTrue(newLexerATNConfig3(viaNonGreedy, s4, ()).passedThroughNonGreedyDecision);
    test:assertEquals(viaNonGreedy.hash(), -920473828);
    test:assertTrue(viaNonGreedy.'equals(newLexerATNConfig4(viaGreedy, nonGreedy)));
    test:assertFalse(newLexerATNConfig4(l1, s4).'equals(newLexerATNConfig4(viaNonGreedy, s4)));
    test:assertEquals(l1.toString(), "(3,1,[9 $],{1:2}?)");
}
