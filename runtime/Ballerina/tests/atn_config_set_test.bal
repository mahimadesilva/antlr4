// Tests that configuration sets add, merge, print, hash (K27) and compare (K65, K66) as
// Java's ATNConfigSet and OrderedATNConfigSet do, with Java's read-only messages (K67)
// (PORTING.md D106 to D111). The semantic context is a predicate, since Java hashes its
// empty one by identity (K56). optimizeConfigs needs atn_simulator.go (file 27); only its
// read-only error is tested here. The expected values were printed by Java's classes
// (experiments/ref/ConfigSetCheck.java, 2026-12-03).

import ballerina/test;

function bitsOf(int... vs) returns BitSet {
    BitSet b = newBitSet();
    foreach int v in vs {
        b.add(v);
    }
    return b;
}

function panicMessage(any|error e) returns string {
    return e is error ? e.message() : "no exception";
}

@test:Config {}
function configSetsMatchJava() {
    BasicState s3 = numberedState(3);
    BasicState s4 = numberedState(4);
    Predicate pred = newPredicate(1, 2, false);
    PredictionContext ctx9 = singletonBasePredictionContextCreate(BasePredictionContextEMPTY, 9);
    PredictionContext ctx8 = singletonBasePredictionContextCreate(BasePredictionContextEMPTY, 8);

    ATNConfigSet set = newATNConfigSet(false);
    test:assertTrue(set.add(newATNConfig5(s3, 1, ctx9, pred), ()));
    test:assertTrue(set.add(newATNConfig5(s3, 1, ctx8, pred), ()));
    test:assertTrue(set.add(newATNConfig5(s4, 2, ctx9, pred), ()));
    test:assertEquals(set.configs.length(), 2);
    test:assertEquals(set.toString(), "[(3,1,[[8 $, 9 $]],{1:2}?), (4,2,[9 $],{1:2}?)],hasSemanticContext=true");
    test:assertEquals(set.hash(), -610677078); // K27
    test:assertEquals(set.alts().toString(), "{1, 2}");
    test:assertEquals(set.getStates().len(), 2);
    test:assertEquals(set.getPredicates().length(), 2);
    test:assertFalse(set.dipsIntoOuterContext);

    ATNConfig deep = newATNConfig5(s4, 2, ctx8, pred);
    deep.setReachesIntoOuterContext(3);
    deep.setPrecedenceFilterSuppressed(true);
    _ = set.add(deep, ());
    test:assertEquals(set.configs[1].getReachesIntoOuterContext(), 3);
    test:assertTrue(set.configs[1].getPrecedenceFilterSuppressed());
    test:assertTrue(set.dipsIntoOuterContext);
    test:assertEquals(set.toString(), "[(3,1,[[8 $, 9 $]],{1:2}?), (4,2,[[8 $, 9 $]],{1:2}?,up=3)],hasSemanticContext=true,dipsIntoOuterContext");
    set.uniqueAlt = 2;
    set.conflictingAlts = bitsOf(1, 2);
    test:assertEquals(set.toString(), "[(3,1,[[8 $, 9 $]],{1:2}?), (4,2,[[8 $, 9 $]],{1:2}?,up=3)],hasSemanticContext=true,uniqueAlt=2,conflictingAlts={1, 2},dipsIntoOuterContext");

    ATNConfigSet a = newATNConfigSet(false);
    ATNConfigSet b = newATNConfigSet(false);
    _ = a.add(newATNConfig5(s3, 1, ctx9, pred), ());
    _ = b.add(newATNConfig5(s3, 1, ctx9, pred), ());
    test:assertTrue(a.'equals(b));
    a.conflictingAlts = bitsOf(1, 2);
    b.conflictingAlts = bitsOf(1, 2);
    test:assertFalse(a.'equals(b)); // K65: Go said true
    BitSet shared = bitsOf(1, 2);
    a.conflictingAlts = shared;
    b.conflictingAlts = shared;
    test:assertTrue(a.'equals(b));
    b.uniqueAlt = 1;
    test:assertFalse(a.'equals(b));
    test:assertTrue(newATNConfigSet(false).'equals(newATNConfigSet(false))); // K66: Go said false
    test:assertFalse(newATNConfigSet(false).'equals(newATNConfigSet(true)));
    ATNConfigSet order1 = newATNConfigSet(false);
    _ = order1.add(newATNConfig5(s3, 1, ctx9, pred), ());
    _ = order1.add(newATNConfig5(s4, 1, ctx9, pred), ());
    ATNConfigSet order2 = newATNConfigSet(false);
    _ = order2.add(newATNConfig5(s4, 1, ctx9, pred), ());
    _ = order2.add(newATNConfig5(s3, 1, ctx9, pred), ());
    test:assertFalse(order1.'equals(order2));

    // K58 through add: a full-context set keeps $
    ATNConfigSet full = newATNConfigSet(true);
    _ = full.add(newATNConfig5(s3, 1, BasePredictionContextEMPTY, pred), ());
    _ = full.add(newATNConfig5(s3, 1, ctx9, pred), ());
    test:assertEquals(full.toString(), "[(3,1,[[9 $, $]],{1:2}?)],hasSemanticContext=true");

    test:assertTrue(set.contains(newATNConfig5(s3, 1, BasePredictionContextEMPTY, pred)));
    test:assertFalse(set.contains(newATNConfig5(s3, 5, BasePredictionContextEMPTY, pred)));
    test:assertTrue(set.containsFast(newATNConfig5(s3, 1, BasePredictionContextEMPTY, pred)));
    ATNConfigSet cleared = newATNConfigSet(false);
    _ = cleared.add(newATNConfig5(s3, 1, ctx9, pred), ());
    cleared.clear();
    test:assertEquals(cleared.configs.length(), 0);
    test:assertEquals(cleared.hash(), 1);
    _ = cleared.add(newATNConfig5(s3, 1, ctx9, pred), ());
    test:assertEquals(cleared.configs.length(), 1);

    ATNConfigSet ro = newATNConfigSet(false);
    _ = ro.add(newATNConfig5(s3, 1, ctx9, pred), ());
    ro.readOnly = true;
    test:assertEquals(ro.hash(), -1140642435);
    test:assertEquals(panicMessage(trap ro.add(newATNConfig5(s4, 1, ctx9, pred), ())), "This set is readonly"); // K67
    test:assertEquals(panicMessage(trap ro.contains(newATNConfig5(s4, 1, ctx9, pred))), "This method is not implemented for readonly sets.");
    test:assertEquals(panicMessage(trap ro.optimizeConfigs(new BaseATNSimulator())), "This set is readonly");
    test:assertEquals(panicMessage(trap ro.clear()), "This set is readonly");

    ATNConfigSet ordered = newOrderedATNConfigSet();
    _ = ordered.add(newLexerATNConfig6(s3, 1, ctx9), ());
    _ = ordered.add(newLexerATNConfig6(s3, 1, ctx8), ());
    _ = ordered.add(newLexerATNConfig6(s3, 1, singletonBasePredictionContextCreate(BasePredictionContextEMPTY, 9)), ());
    test:assertEquals(ordered.configs.length(), 2);
    test:assertEquals(ordered.toString(), "[(3,1,[9 $]), (3,1,[8 $])]");
}
