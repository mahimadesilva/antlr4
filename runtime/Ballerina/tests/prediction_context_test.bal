// Tests that prediction contexts hash (K10, K58), print (K25), compare (K59) and merge
// (K58) as Java's do, and that predictionContextFromRuleContext builds Java's graph
// (PORTING.md D90 to D97). Merges through combineCommonParents, the cache and
// getCachedBasePredictionContext (K60) were added with comparators.go (file 25). The
// expected values were printed by Java's PredictionContext classes
// (experiments/ref/PcCheck.java, 2026-12-03).

import ballerina/test;

final int pcDollar = BasePredictionContextEmptyReturnState;

function pcS(PredictionContext? parent, int rs) returns PredictionContext {
    return singletonBasePredictionContextCreate(parent, rs);
}

@test:Config {}
function predictionContextHashesMatchJava() {
    PredictionContext s5 = pcS(BasePredictionContextEMPTY, 5);
    PredictionContext s7 = pcS(BasePredictionContextEMPTY, 7);
    test:assertEquals(BasePredictionContextEMPTY.hash(), 1364076727); // K10
    test:assertEquals(newEmptyPredictionContext().hash(), 1364076727);
    test:assertEquals(s5.hash(), -1945155560);
    test:assertEquals(pcS(s5, 7).hash(), 1911705306);
    test:assertEquals(newArrayPredictionContext([BasePredictionContextEMPTY, ()], [5, pcDollar]).hash(), -417433211); // K58
    test:assertEquals(newArrayPredictionContext([s5, s7], [1, 2]).hash(), 1159494543);
    test:assertEquals(newArrayPredictionContext([()], [pcDollar]).hash(), 786443632);
}

@test:Config {}
function predictionContextTextMatchesJava() {
    PredictionContext s5 = pcS(BasePredictionContextEMPTY, 5);
    PredictionContext s7 = pcS(BasePredictionContextEMPTY, 7);
    test:assertEquals(BasePredictionContextEMPTY.toString(), "$");
    test:assertEquals(s5.toString(), "5 $");
    test:assertEquals(pcS(s5, 7).toString(), "7 5 $");
    test:assertEquals(newArrayPredictionContext([BasePredictionContextEMPTY, ()], [5, pcDollar]).toString(), "[5 $, $]"); // K25
    test:assertEquals(newArrayPredictionContext([s5, s7], [1, 2]).toString(), "[1 5 $, 2 7 $]");
    test:assertEquals(newArrayPredictionContext([()], [pcDollar]).toString(), "[]");
    test:assertEquals(pcS((), 9).toString(), "9");
}

@test:Config {}
function predictionContextEqualityMatchesJava() {
    PredictionContext s5 = pcS(BasePredictionContextEMPTY, 5);
    PredictionContext s7 = pcS(BasePredictionContextEMPTY, 7);
    PredictionContext a5e = newArrayPredictionContext([BasePredictionContextEMPTY, ()], [5, pcDollar]);
    PredictionContext a57 = newArrayPredictionContext([s5, s7], [1, 2]);
    PredictionContext aDollar = newArrayPredictionContext([()], [pcDollar]);
    test:assertTrue(s5.'equals(pcS(BasePredictionContextEMPTY, 5)));
    test:assertFalse(s5.'equals(s7));
    test:assertFalse(s5.'equals(BasePredictionContextEMPTY));
    test:assertFalse(BasePredictionContextEMPTY.'equals(s5));
    test:assertFalse(BasePredictionContextEMPTY.'equals(aDollar)); // K59
    test:assertFalse(BasePredictionContextEMPTY.'equals(())); // K59
    test:assertTrue(a5e.'equals(newArrayPredictionContext([BasePredictionContextEMPTY, ()], [5, pcDollar])));
    test:assertFalse(a57.'equals(a5e));
    test:assertTrue(pcS(s5, 7).'equals(pcS(pcS(BasePredictionContextEMPTY, 5), 7)));

    test:assertTrue(aDollar.isEmpty());
    test:assertFalse(a5e.isEmpty());
    test:assertTrue(a5e.hasEmptyPath());
    test:assertFalse(s5.hasEmptyPath());
    test:assertTrue(BasePredictionContextEMPTY.hasEmptyPath());
    test:assertTrue(pcS((), pcDollar) === BasePredictionContextEMPTY);
    test:assertEquals(a57.getReturnStates(), [1, 2]);
    test:assertEquals(s5.getReturnStates(), [5]);
    test:assertEquals(a57.'type(), PredictionContextArray);
}

@test:Config {}
function predictionContextMergesMatchJava() {
    PredictionContext s5 = pcS(BasePredictionContextEMPTY, 5);
    PredictionContext s7 = pcS(BasePredictionContextEMPTY, 7);
    PredictionContext a5e = newArrayPredictionContext([BasePredictionContextEMPTY, ()], [5, pcDollar]);
    PredictionContext a57 = newArrayPredictionContext([s5, s7], [1, 2]);

    test:assertEquals(merge(BasePredictionContextEMPTY, s5, true, ()).toString(), "$");
    // K58: Go gave [5 $] for these two
    test:assertEquals(merge(BasePredictionContextEMPTY, s5, false, ()).toString(), "[5 $, $]");
    test:assertEquals(merge(s5, BasePredictionContextEMPTY, false, ()).toString(), "[5 $, $]");
    test:assertEquals(merge(BasePredictionContextEMPTY, BasePredictionContextEMPTY, false, ()).toString(), "$");
    test:assertEquals(merge(s5, s7, true, ()).toString(), "[5 $, 7 $]");
    test:assertEquals(merge(pcS(s5, 9), pcS(s7, 9), true, ()).toString(), "9 [5 $, 7 $]");
    test:assertEquals(merge(pcS(s5, 9), pcS(s7, 3), true, ()).toString(), "[3 7 $, 9 5 $]");
    PredictionContext x9 = pcS(s5, 9);
    test:assertTrue(merge(x9, pcS(pcS(BasePredictionContextEMPTY, 5), 9), true, ()) === x9);
    // K58: $ becomes [$] and merges into the array
    test:assertTrue(merge(a5e, BasePredictionContextEMPTY, false, ()) === a5e);
    test:assertEquals(merge(a5e, s5, false, ()).toString(), "[5 $, $]");
    test:assertEquals(merge(BasePredictionContextEMPTY, a57, true, ()).toString(), "$");
    PredictionContext one1 = newArrayPredictionContext([pcS(BasePredictionContextEMPTY, 1)], [5]);
    PredictionContext one2 = newArrayPredictionContext([pcS(BasePredictionContextEMPTY, 2)], [5]);
    PredictionContext k1 = merge(one1, one2, true, ());
    test:assertEquals(k1.toString(), "5 [1 $, 2 $]");
    test:assertEquals(k1.'type(), PredictionContextSingleton);
    PredictionContext aDollar = newArrayPredictionContext([()], [pcDollar]);
    test:assertFalse(merge(aDollar, newArrayPredictionContext([()], [pcDollar]), false, ()) === BasePredictionContextEMPTY);
    test:assertTrue(merge(aDollar, newArrayPredictionContext([()], [pcDollar]), false, ()) === aDollar);
}

@test:Config {}
function predictionContextFromRuleContextMatchesJava() {
    // State 1 calls a rule whose follow state is 2; state 3 calls one whose follow state is 4.
    ATN atn = newATN(ATNTypeParser, 10);
    BasicState[] st = [];
    foreach int i in 0 ..< 5 {
        BasicState b = newBasicState();
        atn.addState(b);
        st.push(b);
    }
    RuleStartState ruleStart = newRuleStartState();
    atn.addState(ruleStart);
    st[1].addTransition(newRuleTransition(ruleStart, 0, 0, st[2]), -1);
    st[3].addTransition(newRuleTransition(ruleStart, 0, 0, st[4]), -1);
    BaseParserRuleContext root = newBaseParserRuleContext((), -1);
    BaseParserRuleContext child = newBaseParserRuleContext(root, 1);
    BaseParserRuleContext grandchild = newBaseParserRuleContext(child, 3);
    test:assertEquals(predictionContextFromRuleContext(atn, ()).toString(), "$");
    test:assertTrue(predictionContextFromRuleContext(atn, ParserRuleContextEmpty) === BasePredictionContextEMPTY);
    test:assertEquals(predictionContextFromRuleContext(atn, root).toString(), "$");
    test:assertEquals(predictionContextFromRuleContext(atn, child).toString(), "2 $");
    test:assertEquals(predictionContextFromRuleContext(atn, grandchild).toString(), "4 2 $");
    test:assertEquals(predictionContextFromRuleContext(atn, grandchild).hash(), -1214625135);
}

@test:Config {}
function predictionContextIdsAreDistinct() {
    // Every constructor numbers its context (D91), so VisitRecord can key on the id.
    PredictionContext a = pcS(BasePredictionContextEMPTY, 5);
    PredictionContext b = newArrayPredictionContext([a], [1]);
    PredictionContext c = newEmptyPredictionContext();
    test:assertFalse(a.id == b.id || b.id == c.id || a.id == c.id);
    test:assertFalse(BasePredictionContextEMPTY.id == a.id);
}

// Added with comparators.go (file 25).
@test:Config {}
function predictionContextArrayMergesMatchJava() {
    PredictionContext s5 = pcS(BasePredictionContextEMPTY, 5);
    PredictionContext s7 = pcS(BasePredictionContextEMPTY, 7);
    PredictionContext a57 = newArrayPredictionContext([s5, s7], [1, 2]);
    PredictionContext s5b = pcS(BasePredictionContextEMPTY, 5);
    PredictionContext b3 = newArrayPredictionContext([s5b], [3]);
    PredictionContext m3 = merge(a57, b3, true, ());
    test:assertEquals(m3.toString(), "[1 5 $, 2 7 $, 3 5 $]");
    test:assertTrue(m3.getParent(2) === m3.getParent(0)); // combineCommonParents
    test:assertEquals(m3.hash(), -130637843);
    // K58: Go gave [1 5 $, 2 7 $]
    test:assertEquals(merge(BasePredictionContextEMPTY, a57, false, ()).toString(), "[1 5 $, 2 7 $, $]");
    test:assertEquals(merge(a57, BasePredictionContextEMPTY, false, ()).toString(), "[1 5 $, 2 7 $, $]");
    PredictionContext x1 = newArrayPredictionContext([pcS(BasePredictionContextEMPTY, 7), pcS(BasePredictionContextEMPTY, 5)], [1, 4]);
    test:assertEquals(merge(a57, x1, true, ()).toString(), "[1 [5 $, 7 $], 2 7 $, 4 5 $]");
    test:assertEquals(merge(a57, x1, false, ()).toString(), "[1 [5 $, 7 $], 2 7 $, 4 5 $]");

    // with a merge cache: the second merge is answered from it
    JPCMap mergeCache = newJPCMap(MergeCacheCollection, "test");
    PredictionContext first = merge(a57, b3, true, mergeCache);
    test:assertTrue(merge(a57, b3, true, mergeCache) === first);
    test:assertTrue(merge(b3, a57, true, mergeCache) === first);
}

// Added with comparators.go (file 25).
@test:Config {}
function predictionContextCacheMatchesJava() {
    PredictionContext s5 = pcS(BasePredictionContextEMPTY, 5);
    PredictionContext s5b = pcS(BasePredictionContextEMPTY, 5);
    PredictionContext s7 = pcS(BasePredictionContextEMPTY, 7);
    PredictionContextCache cache = newPredictionContextCache();
    test:assertTrue(cache.add(BasePredictionContextEMPTY) === BasePredictionContextEMPTY);
    test:assertTrue(cache.add(s5) === s5);
    test:assertTrue(cache.add(s5b) === s5);
    var [got, present] = cache.get(s5b);
    test:assertTrue(present);
    test:assertTrue(got === s5);
    var [_, present7] = cache.get(s7);
    test:assertFalse(present7);
    test:assertEquals(cache.length(), 1);

    PredictionContext ctx9 = pcS(pcS(BasePredictionContextEMPTY, 5), 9);
    VisitRecord visited = newVisitRecord();
    PredictionContext cached = getCachedBasePredictionContext(ctx9, cache, visited);
    test:assertEquals(cached.toString(), "9 5 $");
    test:assertTrue(cached.'equals(ctx9));
    // K60 (Go kept): Java rebuilds ctx9 on the cached parent s5; Go keeps ctx9, whose
    // parent is equal to s5 but another object
    test:assertFalse(cached.getParent(0) === s5);
    test:assertTrue(cached === ctx9);
    test:assertEquals(cache.length(), 2);
    test:assertTrue(getCachedBasePredictionContext(ctx9, cache, visited) === cached);
    test:assertTrue(getCachedBasePredictionContext(BasePredictionContextEMPTY, cache, visited) === BasePredictionContextEMPTY);
    PredictionContext arrCtx = newArrayPredictionContext([pcS(BasePredictionContextEMPTY, 5), pcS(BasePredictionContextEMPTY, 7)], [1, 2]);
    test:assertEquals(getCachedBasePredictionContext(arrCtx, cache, visited).toString(), "[1 5 $, 2 7 $]");
    test:assertEquals(cache.length(), 4);
    visited.release();
}
