import ballerina/test;

// D167: the simulator on experiments/ref/atn/DLexer.g4's serialized ATN (dLexerATN, from
// tests/atn_deserializer_test.bal), through BaseLexer, against Java's LexerInterpreter
// (experiments/ref/LexerAtnSimulatorCheck.java): the tokens, the errors (each a
// LexerNoViableAltException returned by the match chain, Q3b), the simulator's line and
// column, and every state and edge of each mode's DFA. The second pass lexes the same text
// again over the DFA the first pass built.
final string dLexerText = "abc 12 0 \"s t\" // c\n<in>x kw \u{1F600} #id $ 09\"open <ab";

function dLexerDecisionToDFA(ATN atn) returns DFA[] {
    DFA[] dfas = [];
    foreach int i in 0 ..< atn.decisionToState.length() {
        dfas.push(newDFA(atn.decisionToState[i], i));
    }
    return dfas;
}

function lexerSimPass(BaseLexer lexer, LexerATNSimulator sim, string[] log) returns string[] {
    string[] lines = [];
    Token[] tokens = lexer.getAllTokens();
    lines.push(...log);
    foreach Token t in tokens {
        lines.push(t.toString());
    }
    lines.push("line " + sim.getLine().toString() + " col " + sim.getCharPositionInLine().toString());
    foreach int m in 0 ..< 2 {
        DFA dfa = sim.getDFA(m);
        lines.push("dfa " + m.toString());
        string dfaText = dfa.toLexerString();
        if dfaText != "" {
            lines.push(...re `\n`.split(dfaText.substring(0, dfaText.length() - 1)));
        }
        foreach DFAState d in dfa.sortedStates() {
            string[] b = ["state " + d.stateNumber.toString() + (d.isAcceptState ? " accept " + d.prediction.toString() : "")
                + (d.lexerActionExecutor !is () ? " actions" : "")];
            DFAState?[]? edges = d.getEdges();
            if edges !is () {
                foreach int i in 0 ..< edges.length() {
                    DFAState? e = edges[i];
                    if e !is () {
                        b.push(" " + i.toString() + "->" + e.stateNumber.toString());
                    }
                }
            }
            lines.push(string:'join("", ...b));
        }
    }
    return lines;
}

@test:Config {}
function lexerATNSimulatorMatchesJava() {
    ATN atn = newATNDeserializer(()).deserialize(dLexerATN);
    BaseLexer lexer = newBaseLexer(newInputStream(dLexerText));
    LexerATNSimulator sim = newLexerATNSimulator(lexer, atn, dLexerDecisionToDFA(atn), newPredictionContextCache());
    lexer.interpreter = sim;
    lexer.removeErrorListeners();
    string[] log = [];
    lexer.addErrorListener(new RecordingListener("l", log));

    string[] expected = [
        "l.syntaxError(null,2,15,token recognition error at: '$',e)",
        "l.syntaxError(null,2,19,token recognition error at: '\"open <ab',e)",
        "[@-1,0:2='abc',<1>,1:0]",
        "[@-1,4:5='12',<2>,1:4]",
        "[@-1,7:7='0',<2>,1:7]",
        "[@-1,9:13='\"s t\"',<3>,1:9]",
        "[@-1,15:19='// c\\n',<5>,channel=2,1:15]",
        "[@-1,20:20='<',<6>,2:0]",
        "[@-1,21:22='in',<10>,2:1]",
        "[@-1,23:23='>',<9>,2:3]",
        "[@-1,24:24='x',<1>,2:4]",
        "[@-1,26:27='kw',<1>,2:6]",
        "[@-1,29:29='😀',<7>,2:9]",
        "[@-1,31:33='#id',<1>,2:11]",
        "[@-1,37:37='0',<2>,2:17]",
        "[@-1,38:38='9',<2>,2:18]",
        "line 2 col 28",
        "dfa 0",
        "state 0 32->2 34->5 35->14 36->2147483647 47->7 48->4 49->3 57->3 60->10 97->1 105->1 107->11 120->1",
        "state 1 accept 1 32->2147483647 98->1 99->1 100->1",
        "state 2 accept 4 actions 34->2147483647 35->2147483647 36->2147483647 47->2147483647 48->2147483647 49->2147483647 107->2147483647",
        "state 3 accept 2 32->2147483647 34->2147483647 50->3",
        "state 4 accept 2 32->2147483647 57->2147483647",
        "state 5 32->5 34->6 60->5 97->5 98->5 101->5 110->5 111->5 112->5 115->5 116->5",
        "state 6 accept 3 32->2147483647",
        "state 7 47->8",
        "state 8 10->9 32->8 99->8",
        "state 9 accept 5 actions 60->2147483647",
        "state 10 accept 6 actions 105->2147483647",
        "state 11 accept 1 119->12",
        "state 12 accept 1 32->2147483647",
        "state 13 accept 7 32->2147483647",
        "state 14 accept 11 actions 105->2147483647",
        "dfa 1",
        "s0-'>'->:s2=>9",
        "s0-'i'->:s1=>10",
        ":s1=>10-'n'->:s1=>10",
        "state 0 62->2 105->1",
        "state 1 accept 10 62->2147483647 110->1",
        "state 2 accept 9 actions 120->2147483647"
    ];
    test:assertEquals(lexerSimPass(lexer, sim, log), expected);

    // the same text again, over the DFA built by the first pass
    log.removeAll();
    lexer.setInputStream(newInputStream(dLexerText));
    test:assertEquals(lexerSimPass(lexer, sim, log), expected);

    test:assertEquals([sim.getTokenName(-1), sim.getTokenName(97)], ["EOF", "'a'"]);
    // K109: Go writes the whole code point; Java's (char)t keeps its low 16 bits
    test:assertEquals(sim.getTokenName(0x1F600), "'\u{1F600}'");

    LexerATNSimulator other = newLexerATNSimulator((), atn, dLexerDecisionToDFA(atn), ());
    other.copyState(sim);
    test:assertEquals([other.getLine(), other.getCharPositionInLine(), other.mode, other.startIndex],
        [sim.getLine(), sim.getCharPositionInLine(), sim.mode, sim.startIndex]);
    other.reset();
    test:assertEquals([other.getLine(), other.getCharPositionInLine(), other.mode, other.startIndex], [1, 0, 0, -1]);
}

// Q3b: a failed match returns the exception and releases its mark, and a match at EOF
// returns EOF; Java throws LexerNoViableAltException and returns EOF.
@test:Config {}
function lexerATNSimulatorReturnsTheException() {
    ATN atn = newATNDeserializer(()).deserialize(dLexerATN);
    LexerATNSimulator sim = newLexerATNSimulator((), atn, dLexerDecisionToDFA(atn), ());
    InputStream input = newInputStream("$");
    int|RecognitionException r = sim.'match(input, 0);
    test:assertTrue(r is LexerNoViableAltException);
    test:assertEquals((<LexerNoViableAltException>r).startIndex, 0);
    test:assertEquals(input.index(), 0);
    InputStream empty = newInputStream("");
    test:assertEquals(sim.'match(empty, 0), TokenEOF);
    // with no recognizer, actions are not run and predicates count as true
    InputStream kw = newInputStream("<kw");
    test:assertEquals(sim.'match(kw, 0), 6);
    test:assertEquals(sim.'match(kw, 1), 10);
    test:assertEquals(sim.matchCalls, 4);
}
