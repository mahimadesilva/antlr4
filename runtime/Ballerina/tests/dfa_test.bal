// Tests that DFAs handle precedence start states (with Java's messages, K74), look up and
// sort their states as Java's DFA does, and Go's setPrecedenceDfa (K73) (PORTING.md D121
// to D124). The text of a DFA with states is tested in dfa_serializer_test.bal. The expected
// values were printed by Java's DFA (experiments/ref/DfaCheck.java, 2026-12-03).

import ballerina/test;

@test:Config {}
function dfasMatchJava() {
    StarLoopEntryState prec = newStarLoopEntryState();
    prec.precedenceRuleDecision = true;
    DFA pd = newDFA(prec, 3);
    test:assertTrue(pd.getPrecedenceDfa());
    DFAState s0 = <DFAState>pd.getS0();
    // Go leaves the start state's edges nil where Java has an empty array; both count 0
    test:assertEquals(s0.numEdges(), 0);
    test:assertTrue(pd.getPrecedenceStartState(2) is ());
    DFAState st = newDFAState(7, newATNConfigSet(false));
    pd.setPrecedenceStartState(2, st);
    test:assertEquals(s0.numEdges(), 3);
    test:assertTrue(pd.getPrecedenceStartState(2) === st);
    test:assertTrue(pd.getPrecedenceStartState(1) is ());
    test:assertTrue(pd.getPrecedenceStartState(-1) is ());
    pd.setPrecedenceStartState(-1, st);
    test:assertEquals(s0.numEdges(), 3);
    pd.setPrecedenceStartState(0, st);
    test:assertEquals(s0.numEdges(), 3);

    DFA d = newDFA(newStarLoopEntryState(), 1);
    test:assertFalse(d.getPrecedenceDfa());
    test:assertTrue(d.getS0() is ());
    test:assertEquals(panicMessage(trap d.getPrecedenceStartState(0)), "Only precedence DFAs may contain a precedence start state."); // K74
    test:assertEquals(panicMessage(trap d.setPrecedenceStartState(0, st)), "Only precedence DFAs may contain a precedence start state.");
    test:assertEquals(d.toString((), ()), "");
    test:assertEquals(d.toLexerString(), "");

    BasicState s3 = numberedState(3);
    Predicate pred = newPredicate(1, 2, false);
    ATNConfigSet c1 = newATNConfigSet(false);
    _ = c1.add(newATNConfig5(s3, 1, BasePredictionContextEMPTY, pred), ());
    ATNConfigSet c2 = newATNConfigSet(false);
    _ = c2.add(newATNConfig5(s3, 2, BasePredictionContextEMPTY, pred), ());
    DFAState a = newDFAState(5, c1);
    DFAState b = newDFAState(2, c2);
    test:assertEquals(d.len(), 0);
    var [none, found] = d.get(a);
    test:assertFalse(found);
    test:assertTrue(none is ());
    test:assertEquals(d.sortedStates().length(), 0);
    _ = d.put(a);
    var [_, again] = d.put(b);
    test:assertFalse(again);
    ATNConfigSet c1b = newATNConfigSet(false);
    _ = c1b.add(newATNConfig5(s3, 1, BasePredictionContextEMPTY, pred), ());
    var [got, ok] = d.get(newDFAState(-1, c1b));
    test:assertTrue(ok);
    test:assertTrue(got === a);
    test:assertEquals(d.len(), 2);
    DFAState[] sorted = d.sortedStates();
    test:assertEquals([sorted[0].stateNumber, sorted[1].stateNumber], [2, 5]);

    // Go's setPrecedenceDfa (K73, Go kept): turning it on clears the states and makes a start state
    d.setPrecedenceDfa(true);
    test:assertTrue(d.getPrecedenceDfa());
    test:assertEquals(d.len(), 0);
    test:assertEquals((<DFAState>d.getS0()).numEdges(), 0);
    d.setPrecedenceDfa(false);
    test:assertTrue(d.getS0() is ());
}
