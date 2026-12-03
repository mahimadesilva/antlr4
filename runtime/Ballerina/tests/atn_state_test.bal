// Tests that ATN states and transitions behave as Java's do, including K7's duplicate
// check, K51's decision numbers and K52's nil target (PORTING.md D75). The expected
// values were printed by Java's ATNState and Transition classes
// (experiments/ref/AtnStateCheck.java, 2026-12-03).

import ballerina/test;

function numbered(int n) returns BasicState {
    BasicState s = newBasicState();
    s.setStateNumber(n);
    return s;
}

function transitionTargets(ATNState s) returns string[] {
    string[] r = [];
    foreach Transition t in s.getTransitions() {
        r.push((<ATNState>t.getTarget()).getStateNumber().toString() + ":" + sprint(t));
    }
    return r;
}

@test:Config {}
function addTransitionMatchesJava() {
    BasicState t2 = numbered(2);
    BasicState t3 = numbered(3);

    BasicState e = numbered(1);
    e.addTransition(newEpsilonTransition(t2, -1), -1);
    e.addTransition(newEpsilonTransition(t2, -1), -1);
    e.addTransition(newEpsilonTransition(t3, -1), -1);
    test:assertEquals(transitionTargets(e), ["2:epsilon", "3:epsilon"]);
    test:assertTrue(e.getEpsilonOnlyTransitions());

    BasicState a = numbered(4);
    a.addTransition(newAtomTransition(t2, 5), -1);
    a.addTransition(newAtomTransition(t2, 5), -1);
    a.addTransition(newAtomTransition(t2, 6), -1);
    a.addTransition(newAtomTransition(t3, 5), -1);
    a.addTransition(newRangeTransition(t2, 5, 5), -1);
    a.addTransition(newAtomTransition(t3, 9), 0);
    test:assertEquals(transitionTargets(a), ["3:9", "2:5", "2:6", "3:5"]);
    test:assertFalse(a.getEpsilonOnlyTransitions());

    // Java also prints "ATN state 5 has both epsilon and non-epsilon transitions." to stderr.
    BasicState m = numbered(5);
    m.addTransition(newAtomTransition(t2, 5), -1);
    m.addTransition(newEpsilonTransition(t3, -1), -1);
    test:assertFalse(m.getEpsilonOnlyTransitions());
    test:assertEquals(m.getTransitions().length(), 2);

    test:assertEquals(t2.toString(), "2");
    test:assertEquals(t2.hash(), 2);
    RuleStopState rs = newRuleStopState();
    rs.setStateNumber(2);
    test:assertTrue(t2.'equals(rs));
    test:assertFalse(t2.'equals(t3));
}

@test:Config {}
function atnStateTypesMatchJava() {
    test:assertEquals(newPlusLoopbackState().getDecision(), -1);
    test:assertEquals(newBasicBlockStartState().getDecision(), -1);
    test:assertEquals(newPlusBlockStartState().getDecision(), -1);
    test:assertEquals(newStarBlockStartState().getDecision(), -1);
    test:assertEquals(newStarLoopEntryState().getDecision(), -1);
    test:assertEquals(newTokensStartState().getDecision(), -1);
    test:assertEquals(newStarLoopEntryState().getStateType(), 10);
    test:assertEquals(newRuleStopState().getStateType(), 7);

    // distinct classes (D67): identical members don't make one state pass another's test
    any b = newBasicState();
    any r = newRuleStopState();
    any p = newPlusLoopbackState();
    test:assertFalse(b is RuleStopState);
    test:assertTrue(r is RuleStopState);
    test:assertFalse(p is TokensStartState);
    test:assertTrue(p is DecisionState);
    test:assertFalse(b is DecisionState);
    any sb = newStarBlockStartState();
    test:assertTrue(sb is BlockStartState);
    test:assertFalse(sb is BasicBlockStartState);

    // distinct transition classes (D73), added after review R-14to21-8: SetTransition and
    // WildcardTransition have identical members, and NotSetTransition embeds SetTransition
    BasicState t = numbered(2);
    any set = newSetTransition(t, ());
    any wildcard = newWildcardTransition(t);
    any notSet = newNotSetTransition(t, ());
    any pred = newPredicateTransition(t, 1, 2, false);
    test:assertTrue(set is SetTransition);
    test:assertFalse(wildcard is SetTransition);
    test:assertFalse(set is WildcardTransition);
    test:assertFalse(notSet is SetTransition);
    test:assertTrue(pred is AbstractPredicateTransition);
    test:assertFalse(set is AbstractPredicateTransition);
}

@test:Config {}
function moreTransitionsMatchJava() {
    BasicState t2 = numbered(2);
    // a non-BMP range matches its own code points
    RangeTransition r = newRangeTransition(t2, 0x1F600, 0x1F601);
    test:assertTrue(r.matches(0x1F600, 0, 0));
    test:assertFalse(r.matches(0x1F602, 0, 0));
    // a nil set gives {0} (Token.INVALID_TYPE), as Java's IntervalSet.of(Token.INVALID_TYPE)
    test:assertEquals(sprint(newNotSetTransition(t2, ())), "~0");
    // a rule transition rejects a nil rule start state, but not a nil follow state
    RuleTransition|error nilStart = trap newRuleTransition((), 1, 0, t2);
    test:assertTrue(nilStart is error);
    RuleTransition|error nilFollow = trap newRuleTransition(newRuleStartState(), 1, 0, ());
    test:assertFalse(nilFollow is error);
}

function labelText(Transition t) returns string {
    IntervalSet? l = t.getLabel();
    return l is () ? "null" : l.toString();
}

function matchesText(Transition t) returns string {
    return string:'join(",", t.matches(2, 1, 10).toString(), t.matches(5, 1, 10).toString(),
            t.matches(11, 1, 10).toString(), t.matches(98, 1, 200).toString());
}

@test:Config {}
function transitionsMatchJava() {
    BasicState t2 = numbered(2);
    BasicState t3 = numbered(3);
    IntervalSet set = newIntervalSet();
    set.addRange(1, 3);

    // [transition, toString, epsilon, type, label, matches]
    [Transition, string, boolean, int, string, string][] cases = [
        [newAtomTransition(t2, 5), "5", false, 5, "5", "false,true,false,false"],
        [newRangeTransition(t2, 97, 99), "'a'..'c'", false, 2, "{97..99}", "false,false,false,true"],
        [newRangeTransition(t2, 0x1F600, 0x1F601), "'\u{1F600}'..'\u{1F601}'", false, 2, "{128512..128513}", "false,false,false,false"],
        [newEpsilonTransition(t2, -1), "epsilon", true, 1, "null", "false,false,false,false"],
        [newPredicateTransition(t2, 1, 2, false), "pred_1:2", true, 4, "null", "false,false,false,false"],
        [newActionTransition(t2, 1, 3, false), "action_1:3", true, 6, "null", "false,false,false,false"],
        [newSetTransition(t2, set), "{1..3}", false, 7, "{1..3}", "true,false,false,false"],
        [newSetTransition(t2, ()), "0", false, 7, "0", "false,false,false,false"],
        [newNotSetTransition(t2, set), "~{1..3}", false, 8, "{1..3}", "false,true,false,true"],
        [newWildcardTransition(t2), ".", false, 9, "null", "true,true,false,true"],
        [newPrecedencePredicateTransition(t2, 2), "2 >= _p", true, 10, "null", "false,false,false,false"],
        [newRuleTransition(newRuleStartState(), 1, 0, t3), "-", true, 3, "null", "false,false,false,false"]
    ];
    foreach var [t, text, epsilon, ttype, label, matches] in cases {
        if text != "-" {
            test:assertEquals(sprint(t), text);
        }
        test:assertEquals(t.getIsEpsilon(), epsilon);
        test:assertEquals(t.getSerializationType(), ttype);
        test:assertEquals(labelText(t), label);
        test:assertEquals(matchesText(t), matches);
    }

    AtomTransition|error nilTarget = trap newAtomTransition((), 1);
    test:assertTrue(nilTarget is error);
}
