import ballerina/test;

// Expected values from experiments/ref/PredictionModeCheck.java (Java's PredictionMode on the
// same configuration sets; D200).

function pmState(int n) returns ATNState {
    BasicState s = newBasicState();
    s.setStateNumber(n);
    return s;
}

function pmStop(int n) returns ATNState {
    RuleStopState s = newRuleStopState();
    s.setStateNumber(n);
    return s;
}

function pmBits(int... alts) returns BitSet {
    BitSet b = newBitSet();
    foreach int a in alts {
        b.add(a);
    }
    return b;
}

function pmSorted(BitSet[] sets) returns string[] {
    return sets.map(b => b.toString()).sort();
}

@test:Config {}
function predictionModeMatchesJava() {
    test:assertEquals([PredictionModeSLL, PredictionModeLL, PredictionModeLLExactAmbigDetection], [0, 1, 2]);
    ATNState s1 = pmState(1);
    ATNState s2 = pmState(2);
    ATNState stop3 = pmStop(3);
    PredictionContext x = singletonBasePredictionContextCreate(BasePredictionContextEMPTY, 5);
    PredictionContext y = singletonBasePredictionContextCreate(BasePredictionContextEMPTY, 6);

    ATNConfigSet mixed = newATNConfigSet(false);
    _ = mixed.add(newATNConfig6(stop3, 1, BasePredictionContextEMPTY), ());
    _ = mixed.add(newATNConfig6(s1, 1, BasePredictionContextEMPTY), ());
    ATNConfigSet stops = newATNConfigSet(false);
    _ = stops.add(newATNConfig6(stop3, 1, BasePredictionContextEMPTY), ());
    _ = stops.add(newATNConfig6(stop3, 2, x), ());
    ATNConfigSet empty = newATNConfigSet(false);
    test:assertEquals([predictionModehasConfigInRuleStopState(mixed), predictionModeallConfigsInRuleStopStates(mixed)], [true, false]);
    test:assertEquals([predictionModehasConfigInRuleStopState(stops), predictionModeallConfigsInRuleStopStates(stops)], [true, true]);
    test:assertEquals([predictionModehasConfigInRuleStopState(empty), predictionModeallConfigsInRuleStopStates(empty)], [false, true]);
    test:assertTrue(predictionModehasSLLConflictTerminatingPrediction(PredictionModeSLL, stops));

    ATNConfigSet c = newATNConfigSet(false);
    _ = c.add(newATNConfig6(s1, 1, x), ());
    _ = c.add(newATNConfig6(s1, 2, x), ());
    _ = c.add(newATNConfig6(s2, 1, y), ());
    _ = c.add(newATNConfig6(s2, 3, x), ());
    BitSet[] subsets = predictionModegetConflictingAltSubsets(c);
    test:assertEquals(pmSorted(subsets), ["{1, 2}", "{1}", "{3}"]);
    test:assertTrue(predictionModehasConflictingAltSet(subsets));
    test:assertTrue(predictionModehasNonConflictingAltSet(subsets));
    test:assertFalse(predictionModeallSubsetsConflict(subsets));
    test:assertEquals(predictionModeGetAlts(subsets).toString(), "{1, 2, 3}");
    test:assertEquals(predictionModegetUniqueAlt(subsets), 0);
    test:assertEquals(predictionModegetSingleViableAlt(subsets), 0);
    test:assertEquals(predictionModeresolvesToJustOneViableAlt(subsets), 0);
    AltDict m = predictionModeGetStateToAltMap(c);
    test:assertEquals([(<BitSet>m.get("1")).toString(), (<BitSet>m.get("2")).toString(), m.values().length().toString()],
            ["{1, 2}", "{1, 3}", "2"]);
    test:assertFalse(predictionModehasStateAssociatedWithOneAlt(c));
    test:assertEquals([predictionModehasSLLConflictTerminatingPrediction(PredictionModeSLL, c),
                predictionModehasSLLConflictTerminatingPrediction(PredictionModeLL, c)], [true, true]);

    test:assertEquals(predictionModegetUniqueAlt([pmBits(2), pmBits(2)]), 2);
    test:assertEquals(predictionModegetUniqueAlt([pmBits(1, 2)]), 0);
    test:assertEquals(predictionModegetSingleViableAlt([pmBits(1, 2), pmBits(1, 3)]), 1);
    test:assertEquals(predictionModegetSingleViableAlt([pmBits(1, 2), pmBits(2, 3)]), 0);
    // K5: Java's -1 for an empty list
    test:assertEquals(predictionModegetSingleViableAlt([]), -1);
    // K118: equal values in two BitSets are equal
    test:assertTrue(predictionModeallSubsetsEqual([pmBits(1, 2), pmBits(1, 2)]));
    test:assertFalse(predictionModeallSubsetsEqual([pmBits(1, 2), pmBits(1, 3)]));
    test:assertTrue(predictionModeallSubsetsEqual([pmBits(1, 2)]));
    test:assertFalse(predictionModeallSubsetsConflict([pmBits(1, 2), pmBits(3)]));
}

// K119: in SLL mode the configurations without their predicates go into a set whose
// fullCtx is true, as Java's new ATNConfigSet(), so EMPTY + x merges to [x, $] and the two
// alternatives of s1 no longer conflict. Go's set (fullCtx false) merged to EMPTY and
// returned true.
@test:Config {}
function predictionModeSLLDuplicateSetFollowsJava() {
    ATNState s1 = pmState(1);
    PredictionContext x = singletonBasePredictionContextCreate(BasePredictionContextEMPTY, 5);
    ATNConfigSet k = newATNConfigSet(false);
    _ = k.add(newATNConfig5(s1, 1, BasePredictionContextEMPTY, newPredicate(0, 0, false)), ());
    _ = k.add(newATNConfig6(s1, 1, x), ());
    _ = k.add(newATNConfig6(s1, 2, BasePredictionContextEMPTY), ());
    test:assertTrue(k.hasSemanticContext);
    test:assertEquals([predictionModehasSLLConflictTerminatingPrediction(PredictionModeSLL, k),
                predictionModehasSLLConflictTerminatingPrediction(PredictionModeLL, k)], [false, true]);
    test:assertEquals(pmSorted(predictionModegetConflictingAltSubsets(k)), ["{1, 2}", "{1}"]);
}
