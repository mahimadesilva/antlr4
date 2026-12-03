// Tests that Predicate and PrecedencePredicate hash, compare and print as Java's do,
// including PrecedencePredicate's 32-bit hash (Q8), and that AND and OR filter, compare
// and print as Java's do (K20) (PORTING.md D84). The expected values were printed by
// Java's SemanticContext classes (experiments/ref/SemCtxCheck.java, 2026-12-03). newAND
// and newOR are tested end to end since comparators.go (file 25) was ported.

import ballerina/test;

function andOf(SemanticContext... opnds) returns AND {
    AND a = new;
    a.opnds = opnds;
    return a;
}

function orOf(SemanticContext... opnds) returns OR {
    OR o = new;
    o.opnds = opnds;
    return o;
}

@test:Config {}
function andOrMatchJava() {
    Predicate p1 = newPredicate(1, 2, false);
    Predicate p2 = newPredicate(1, 2, true);
    PrecedencePredicate q3 = newPrecedencePredicate(3);
    PrecedencePredicate q5 = newPrecedencePredicate(5);

    // newAND(newAND(p1, q5), q3)'s steps: the filter removes both precedence predicates
    // (K20) and the lowest is put back, at the end (review R-14to21-1). Java's AND holds
    // p1 and q3 only.
    JStore operands = newJStore(semctxEqInst, SemanticContextCollection, "test");
    _ = operands.put(p1);
    _ = operands.put(q5);
    _ = operands.put(q3);
    PrecedencePredicate[] filtered = precedencePredicatefilterPrecedencePredicates(operands);
    test:assertEquals(filtered.length(), 2);
    test:assertEquals(operands.len(), 1);
    _ = operands.put(q3);
    any[] vs = operands.values();
    test:assertEquals(vs.length(), 2);
    test:assertTrue(vs[0] === p1);
    test:assertTrue(vs[1] === q3);
    test:assertEquals(andOf(p1, q3).toString(), "{1:2}?&&{3>=prec}?");

    // Java: AND(q3, q5) is {3>=prec}? and OR(q3, q5) is {5>=prec}? (one operand each).
    JStore precs = newJStore(semctxEqInst, SemanticContextCollection, "test");
    _ = precs.put(q3);
    _ = precs.put(q5);
    _ = precedencePredicatefilterPrecedencePredicates(precs);
    test:assertEquals(precs.len(), 0);
    test:assertEquals(precs.values().length(), 0);

    // Java's Arrays.equals: different lengths are unequal both ways (K20).
    AND one = andOf(p1);
    AND two = andOf(p1, p2);
    test:assertFalse(one.'equals(two));
    test:assertFalse(two.'equals(one));
    test:assertTrue(two.'equals(andOf(p1, p2)));
    test:assertFalse(two.'equals(orOf(p1, p2)));
    test:assertEquals(two.toString(), "{1:2}?&&{1:2}?");
    test:assertEquals(orOf(p1, p2).toString(), "{1:2}?||{1:2}?");

    // the fast paths of and() and or()
    test:assertTrue(semanticContextandContext((), p1) === p1);
    test:assertTrue(semanticContextandContext(p1, SemanticContextNone) === p1);
    test:assertTrue(semanticContextorContext(p1, ()) === p1);
    test:assertTrue(semanticContextorContext(p1, SemanticContextNone) === SemanticContextNone);

    // distinct classes (D80): AND and OR have identical members
    any a = andOf(p1);
    test:assertTrue(a is AND);
    test:assertFalse(a is OR);
}

@test:Config {}
function predicatesMatchJava() {
    Predicate p1 = newPredicate(1, 2, false);
    Predicate p2 = newPredicate(1, 2, true);
    Predicate p3 = newPredicate(1, 2, false);
    test:assertEquals(p1.hash(), -135336101);
    test:assertEquals(p2.hash(), -2106402878);
    test:assertEquals(SemanticContextNone.hash(), 495391681);
    test:assertTrue(p1.'equals(p3));
    test:assertFalse(p1.'equals(p2));
    test:assertEquals(p1.toString(), "{1:2}?");

    PrecedencePredicate q1 = newPrecedencePredicate(3);
    test:assertEquals(q1.hash(), 34);
    test:assertEquals(newPrecedencePredicate(-40).hash(), -9);
    test:assertEquals(newPrecedencePredicate(2147483647).hash(), -2147483618);
    test:assertTrue(q1.'equals(newPrecedencePredicate(3)));
    test:assertFalse(q1.'equals(newPrecedencePredicate(4)));
    test:assertFalse(q1.'equals(p1));
    test:assertEquals(q1.toString(), "{3>=prec}?");
    test:assertEquals(q1.compareTo(newPrecedencePredicate(5)), -2);
}

// Added with comparators.go (file 25): newAND and newOR with semctxEqInst.
@test:Config {}
function andOrConstructorsMatchJava() {
    Predicate p1 = newPredicate(1, 2, false);
    Predicate p2 = newPredicate(1, 2, true);
    Predicate p3 = newPredicate(1, 2, false);
    PrecedencePredicate q3 = newPrecedencePredicate(3);
    PrecedencePredicate q5 = newPrecedencePredicate(5);

    AND precAnd = newAND(q3, q5);
    test:assertEquals(precAnd.opnds.length(), 1);
    test:assertEquals(precAnd.toString(), "{3>=prec}?");
    OR precOr = newOR(q3, q5);
    test:assertEquals(precOr.opnds.length(), 1);
    test:assertEquals(precOr.toString(), "{5>=prec}?");

    // K20: Java keeps p1 and the lowest precedence predicate; insertion order (K54, D85)
    AND mixed = newAND(newAND(p1, q5), q3);
    test:assertEquals(mixed.opnds.length(), 2);
    test:assertTrue(mixed.opnds[0] === p1);
    test:assertTrue(mixed.opnds[1].'equals(q3));
    test:assertEquals(mixed.toString(), "{1:2}?&&{3>=prec}?");

    test:assertEquals(newAND(p1, p3).opnds.length(), 1);
    AND two = newAND(p1, p2);
    test:assertEquals(two.opnds.length(), 2);
    test:assertEquals(two.toString(), "{1:2}?&&{1:2}?");
    test:assertEquals(newOR(p1, p2).toString(), "{1:2}?||{1:2}?");
    test:assertTrue(semanticContextandContext(p1, p3) === p1);
}
