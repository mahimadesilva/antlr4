// Tests that parser and lexer DFA dumps match Java's DFASerializer and LexerDFASerializer,
// through the serializers and through DFA.toString/toLexerString (deferred from D124):
// edge labels follow Java's Vocabulary.getDisplayName (K25), predicate lists are joined
// with ", " (K76), and an empty dump is Go's "" where Java's is null (K77, Go kept)
// (PORTING.md D126 to D130). The expected values were printed by Java's classes
// (experiments/ref/DfaSerializerCheck.java, 2026-12-03).

import ballerina/test;

// A DFA state with its own configuration set (alt = n + 1), so the DFA's store keeps the
// states apart.
function serializerState(int n) returns DFAState {
    ATNConfigSet set = newATNConfigSet(false);
    _ = set.add(newATNConfig5(numberedState(3), n + 1, BasePredictionContextEMPTY, newPredicate(1, 2, false)), ());
    return newDFAState(n, set);
}

@test:Config {}
function parserDfaDumpsMatchJava() {
    // Java's generated names have null where Go's have ""
    string[] literalNames = ["", "'a'", ""];
    string[] symbolicNames = ["", "A", "B"];

    DFA d = newDFA(newStarLoopEntryState(), 0);
    DFAState s0 = serializerState(0);
    DFAState s1 = serializerState(1);
    DFAState s2 = serializerState(2);
    DFAState s3 = serializerState(3);
    DFAState s4 = serializerState(4);
    s1.isAcceptState = true;
    s1.setPrediction(1);
    s2.isAcceptState = true;
    s2.setPrediction(ATNInvalidAltNumber);
    s2.predicates = [newPredPrediction(newPredicate(1, 2, false), 1), newPredPrediction(newPredicate(1, 3, false), 2)];
    s3.isAcceptState = true;
    s3.requiresFullContext = true;
    s3.setPrediction(2);
    s0.setEdges([s1, s4, s2, s3, ATNSimulatorError, s4, ()]);
    s4.setEdges([(), (), s1]);
    s3.setEdges([ATNSimulatorError]);
    foreach DFAState s in [s4, s2, s0, s3, s1] {
        _ = d.put(s);
    }
    d.setS0(s0);

    // K25: edge 1 (token type 0) has neither name, so Java prints its number; Go printed
    // "". K76: Go printed the predicates as [({1:2}?, 1) ({1:3}?, 2)].
    string expected = "s0-EOF->:s1=>1\n" +
        "s0-0->s4\n" +
        "s0-'a'->:s2=>[({1:2}?, 1), ({1:3}?, 2)]\n" +
        "s0-B->:s3^=>2\n" +
        "s0-4->s4\n" +
        "s4-'a'->:s1=>1\n";
    test:assertEquals(d.toString(literalNames, symbolicNames), expected);
    DFASerializer ser = newDFASerializer(d, literalNames, symbolicNames);
    test:assertEquals(ser.toString(), expected);
    test:assertEquals(d.toString((), ()), "s0-EOF->:s1=>1\n" +
        "s0-0->s4\n" +
        "s0-1->:s2=>[({1:2}?, 1), ({1:3}?, 2)]\n" +
        "s0-2->:s3^=>2\n" +
        "s0-4->s4\n" +
        "s4-1->:s1=>1\n");

    test:assertEquals([ser.getEdgeLabel(0), ser.getEdgeLabel(1), ser.getEdgeLabel(2), ser.getEdgeLabel(3),
        ser.getEdgeLabel(4), ser.getEdgeLabel(5)], ["EOF", "0", "'a'", "B", "3", "4"]);
    // K25: an empty literal name falls through to the symbolic name, where Go printed ""
    test:assertEquals(newDFASerializer(d, ["", ""], ["", "A"]).getEdgeLabel(2), "A");
    test:assertEquals(newDFASerializer(d, (), ["", "A"]).getEdgeLabel(2), "A");

    test:assertEquals(ser.getStateString(s0), "s0");
    test:assertEquals(ser.getStateString(s1), ":s1=>1");
    test:assertEquals(ser.getStateString(s2), ":s2=>[({1:2}?, 1), ({1:3}?, 2)]");
    test:assertEquals(ser.getStateString(s3), ":s3^=>2");
    DFAState full = serializerState(9);
    full.requiresFullContext = true;
    test:assertEquals(ser.getStateString(full), "s9^");
    DFAState noPreds = serializerState(8);
    noPreds.isAcceptState = true;
    noPreds.setPrediction(3);
    noPreds.predicates = [];
    test:assertEquals(ser.getStateString(noPreds), ":s8=>[]");
}

@test:Config {}
function lexerDfaDumpsMatchJava() {
    DFA ld = newDFA(newStarLoopEntryState(), 0);
    DFAState l0 = serializerState(0);
    DFAState l1 = serializerState(1);
    DFAState l2 = serializerState(2);
    l1.isAcceptState = true;
    l1.setPrediction(5);
    l2.isAcceptState = true;
    l2.setPrediction(6);
    DFAState?[] e0 = [];
    e0.setLength(128);
    e0[10] = l2;
    e0[97] = l1;
    e0[98] = ATNSimulatorError;
    l0.setEdges(e0);
    DFAState?[] e1 = [];
    e1.setLength(128);
    e1[97] = l1;
    e1[0] = l2;
    l1.setEdges(e1);
    foreach DFAState s in [l2, l0, l1] {
        _ = ld.put(s);
    }
    ld.setS0(l0);

    string expected = "s0-'\n'->:s2=>6\n" +
        "s0-'a'->:s1=>5\n" +
        ":s1=>5-'\u{0}'->:s2=>6\n" +
        ":s1=>5-'a'->:s1=>5\n";
    test:assertEquals(ld.toLexerString(), expected);
    LexerDFASerializer ls = newLexerDFASerializer(ld);
    test:assertEquals(ls.toString(), expected);
    test:assertEquals(ls.getEdgeLabel(97), "'a'");
    test:assertEquals(ls.getEdgeLabel(0).toCodePointInts(), [39, 0, 39]);
    // above the DFA's edge range (127), so never in a dump
    test:assertEquals(ls.getEdgeLabel(0xE9).toCodePointInts(), [39, 0xE9, 39]);
    test:assertEquals(ls.getEdgeLabel(0x1F600).toCodePointInts(), [39, 0x1F600, 39]);
    // D129: Java appends the lone surrogate 0xD800
    test:assertEquals(ls.getEdgeLabel(0xD800).toCodePointInts(), [39, 0xFFFD, 39]);
    test:assertEquals(ls.getStateString(l1), ":s1=>5");
}

@test:Config {}
function precedenceDfaDumpsMatchJava() {
    StarLoopEntryState prec = newStarLoopEntryState();
    prec.precedenceRuleDecision = true;
    DFA pd = newDFA(prec, 0);
    // K77 (Go kept): Java's serializer gives null; the start state is not in the store
    test:assertEquals(pd.toString(["", "'a'", ""], ["", "A", "B"]), "");

    DFAState p1 = serializerState(1);
    DFAState p2 = serializerState(2);
    p2.isAcceptState = true;
    p2.setPrediction(1);
    p1.setEdges([(), (), p2]);
    pd.setPrecedenceStartState(1, p1);
    _ = pd.put(p1);
    _ = pd.put(p2);
    // the precedence start state's edge to s1 is not printed
    test:assertEquals(pd.toString(["", "'a'", ""], ["", "A", "B"]), "s1-'a'->:s2=>1\n");
}

@test:Config {}
function emptyDfaDumpsMatchGo() {
    // K77 (Go kept): each of these is "" where Java's serializer gives null; Java's
    // DFA.toString and toLexerString also give "" when there is no start state.
    DFA none = newDFA(newStarLoopEntryState(), 0);
    test:assertEquals(none.toString(["", "'a'"], ()), "");
    test:assertEquals(none.toLexerString(), "");
    test:assertEquals(newDFASerializer(none, (), ()).toString(), "");
    test:assertEquals(newLexerDFASerializer(none).toString(), "");

    DFA noStates = newDFA(newStarLoopEntryState(), 0);
    noStates.setS0(serializerState(0));
    test:assertEquals(noStates.toString((), ()), "");
    test:assertEquals(noStates.toLexerString(), "");

    DFA onlyError = newDFA(newStarLoopEntryState(), 0);
    DFAState e0 = serializerState(0);
    e0.setEdges([(), ATNSimulatorError]);
    _ = onlyError.put(e0);
    _ = onlyError.put(serializerState(1));
    onlyError.setS0(e0);
    test:assertEquals(onlyError.toString((), ()), "");
    test:assertEquals(onlyError.toLexerString(), "");
}
