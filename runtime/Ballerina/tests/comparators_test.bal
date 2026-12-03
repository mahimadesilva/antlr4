// Tests that the comparators hash and compare as Java's do: ATNConfigComparator as
// ATNConfigSet.ConfigEqualityComparator (with K27's 32-bit hash, Q8),
// ATNAltConfigComparator as PredictionMode's AltAndContextConfigEqualityComparator, and
// ObjEqComparator as ObjectEqualityComparator (PORTING.md D103 to D105). The semantic
// context is a predicate, since Java hashes its empty one by identity (K56). The expected
// values were printed by Java's classes (experiments/ref/CompCheck.java, 2026-12-03).

import ballerina/test;

@test:Config {}
function comparatorsMatchJava() {
    BasicState s3 = numberedState(3);
    BasicState s4 = numberedState(4);
    Predicate pred = newPredicate(1, 2, false);
    Predicate pred2 = newPredicate(1, 3, false);
    PredictionContext ctx9 = singletonBasePredictionContextCreate(BasePredictionContextEMPTY, 9);
    PredictionContext ctx8 = singletonBasePredictionContextCreate(BasePredictionContextEMPTY, 8);
    ATNConfig c = newATNConfig5(s3, 1, ctx9, pred);
    // Fresh instances: the module's comparator variables are inferred isolated, so test
    // code can't read them outside a lock statement (E45).
    ATNConfigComparator aConfCompInst = new;
    ATNAltConfigComparator atnAltCfgEqInst = new;
    ObjEqComparator aConfEqInst = new;
    BaseATNConfigComparator atnConfCompInst = new;
    ObjEqComparator pContextEqInst = new;

    test:assertEquals(aConfCompInst.hash1(c), -135124650);
    test:assertEquals(aConfCompInst.hash1(newATNConfig5(s4, 1000000, ctx9, pred2)), 1457127643); // K27
    test:assertTrue(aConfCompInst.equals2(c, newATNConfig5(s3, 1, ctx8, pred)));
    test:assertFalse(aConfCompInst.equals2(c, newATNConfig5(s3, 2, ctx9, pred)));
    test:assertFalse(aConfCompInst.equals2(c, newATNConfig5(s3, 1, ctx9, pred2)));
    test:assertFalse(aConfCompInst.equals2(c, ()));
    test:assertTrue(aConfCompInst.equals2((), ()));

    test:assertEquals(atnAltCfgEqInst.hash1(c), 1356597938);
    test:assertTrue(atnAltCfgEqInst.equals2(c, newATNConfig5(s3, 2, ctx9, pred2)));
    test:assertFalse(atnAltCfgEqInst.equals2(c, newATNConfig5(s3, 1, ctx8, pred)));
    test:assertFalse(atnAltCfgEqInst.equals2(c, newATNConfig5(s4, 1, ctx9, pred)));
    test:assertFalse(atnAltCfgEqInst.equals2(c, ()));

    test:assertEquals(aConfEqInst.hash1(c), c.hash());
    test:assertTrue(aConfEqInst.equals2(c, newATNConfig5(s3, 1, ctx9, pred)));
    test:assertFalse(aConfEqInst.equals2(c, newATNConfig5(s3, 1, ctx8, pred)));

    // BaseATNConfigComparator (no Java counterpart, unused in Go): Equals2 as configLookup's,
    // Hash1 the configuration's own hash
    test:assertEquals(atnConfCompInst.hash1(c), c.hash());
    test:assertTrue(atnConfCompInst.equals2(c, newATNConfig5(s3, 1, ctx8, pred)));

    // K63 (Go kept): a nil value panics in ObjEqComparator
    int|error nilHash = trap pContextEqInst.hash1(());
    test:assertTrue(nilHash is error);
}
