// Tests that DFA states print (K70), hash and compare as Java's DFAState does, that
// BaseATNSimulator.getCachedContext and ATNConfigSet.optimizeConfigs give Java's results
// (K60: equal contexts, kept where Java rebuilds them), and Go's getAltSet (K69) and edge
// helpers (PORTING.md D112 to D117). The semantic context is a predicate, since Java
// hashes its empty one by identity (K56). The expected values were printed by Java's
// classes (experiments/ref/DfaStateCheck.java, 2026-12-03).

import ballerina/test;

@test:Config {}
function dfaStatesMatchJava() {
    BasicState s3 = numberedState(3);
    Predicate pred = newPredicate(1, 2, false);
    Predicate pred2 = newPredicate(1, 3, false);
    PredictionContext ctx9 = singletonBasePredictionContextCreate(BasePredictionContextEMPTY, 9);

    ATNConfigSet set = newATNConfigSet(false);
    _ = set.add(newATNConfig5(s3, 1, ctx9, pred), ());
    _ = set.add(newATNConfig5(s3, 2, ctx9, pred), ());
    DFAState d = newDFAState(5, set);
    test:assertEquals(d.toString(), "5:[(3,1,[9 $],{1:2}?), (3,2,[9 $],{1:2}?)],hasSemanticContext=true");
    test:assertEquals(d.hash(), 977268008);
    d.isAcceptState = true;
    d.setPrediction(2);
    test:assertEquals(d.toString(), "5:[(3,1,[9 $],{1:2}?), (3,2,[9 $],{1:2}?)],hasSemanticContext=true=>2");
    d.predicates = [newPredPrediction(pred, 1), newPredPrediction(pred2, 2)];
    // K70: Go printed [({1:2}?, 1) ({1:3}?, 2)]
    test:assertEquals(d.toString(), "5:[(3,1,[9 $],{1:2}?), (3,2,[9 $],{1:2}?)],hasSemanticContext=true=>[({1:2}?, 1), ({1:3}?, 2)]");
    d.predicates = [];
    test:assertEquals(d.toString(), "5:[(3,1,[9 $],{1:2}?), (3,2,[9 $],{1:2}?)],hasSemanticContext=true=>[]");
    test:assertEquals(newPredPrediction(pred, 3).toString(), "({1:2}?, 3)");

    ATNConfigSet set2 = newATNConfigSet(false);
    _ = set2.add(newATNConfig5(s3, 1, singletonBasePredictionContextCreate(BasePredictionContextEMPTY, 9), pred), ());
    _ = set2.add(newATNConfig5(s3, 2, ctx9, pred), ());
    test:assertTrue(d.'equals(newDFAState(-1, set2)));
    ATNConfigSet set3 = newATNConfigSet(false);
    _ = set3.add(newATNConfig5(s3, 1, ctx9, pred), ());
    test:assertFalse(d.'equals(newDFAState(-1, set3)));
    test:assertEquals(ATNSimulatorError.stateNumber, 2147483647);

    // Go's getAltSet (K69, Go kept): every alt, duplicates included; nil when empty
    _ = set3.add(newATNConfig5(numberedState(4), 1, ctx9, pred), ());
    test:assertEquals(newDFAState(-1, set3).getAltSet(), [1, 1]);
    test:assertEquals(newDFAState(-1, ()).getAltSet(), ());
    test:assertFalse(newDFAState(-1, ()).configs.fullCtx); // K71 (Go kept)

    // edges
    DFAState e = newDFAState(1, ());
    test:assertEquals(e.numEdges(), 0);
    DFAState?[] edges = [];
    edges.setLength(3);
    e.setEdges(edges);
    e.setIthEdge(2, d);
    test:assertEquals(e.numEdges(), 3);
    test:assertTrue(e.getIthEdge(2) === d);
    test:assertTrue(e.getIthEdge(0) is ());
}

@test:Config {}
function cachedContextsMatchJava() {
    BasicState s3 = numberedState(3);
    Predicate pred = newPredicate(1, 2, false);
    PredictionContext ctx9 = singletonBasePredictionContextCreate(BasePredictionContextEMPTY, 9);

    BaseATNSimulator noCache = new;
    test:assertTrue(noCache.getCachedContext(ctx9) === ctx9);

    PredictionContextCache cache = newPredictionContextCache();
    PredictionContext s5 = singletonBasePredictionContextCreate(BasePredictionContextEMPTY, 5);
    _ = cache.add(s5);
    BaseATNSimulator sim = new;
    sim.sharedContextCache_ = cache;
    test:assertTrue(sim.sharedContextCache() === cache);
    ATNConfigSet opt = newATNConfigSet(false);
    PredictionContext deep = singletonBasePredictionContextCreate(singletonBasePredictionContextCreate(BasePredictionContextEMPTY, 5), 9);
    _ = opt.add(newATNConfig5(s3, 1, deep, pred), ());
    _ = opt.add(newATNConfig5(s3, 2, s5, pred), ());
    opt.optimizeConfigs(sim);
    test:assertEquals(opt.toString(), "[(3,1,[9 5 $],{1:2}?), (3,2,[5 $],{1:2}?)],hasSemanticContext=true");
    test:assertEquals(cache.length(), 2);
    test:assertTrue(opt.configs[1].getContext() === s5);
    // K60 (Go kept): Java rebuilds the first context on the cached s5
    PredictionContext first = <PredictionContext>opt.configs[0].getContext();
    test:assertFalse(first.getParent(0) === s5);
    ATNConfigSet empty = newATNConfigSet(false);
    empty.optimizeConfigs(sim);
    test:assertEquals(cache.length(), 2);
}
