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
    // with no recognizer, actions are not run (OPEN's pushMode, so the next match names the
    // mode itself)
    InputStream kw = newInputStream("<kw");
    test:assertEquals(sim.'match(kw, 0), 6);
    test:assertEquals(sim.'match(kw, 1), 10);
    test:assertEquals(sim.matchCalls, 4);

    // ...and predicates count as true (review R-38to40-4; Java's values from
    // experiments/ref/LexerAtnSimulatorEdgeCheck.java): "kw" in mode 0 is ID, which wins the
    // tie with KW by rule order, but KW's configurations (alternative 7, after its predicate)
    // reach the DFA states only because the predicate counted as true
    DFA[] dfas = dLexerDecisionToDFA(atn);
    LexerATNSimulator fresh = newLexerATNSimulator((), atn, dfas, ());
    test:assertEquals(fresh.'match(newInputStream("kw"), 0), 1);
    test:assertEquals(dfas[0].sortedStates().map(d => d.stateNumber.toString() + " " + d.configs.alts().toString()),
        ["0 {1, 2, 3, 4, 5, 6, 7, 8, 9, 10}", "1 {1, 7}", "2 {1, 7}"]);
}

// Review R-38to40-4: experiments/ref/atn/ELexer.g4's serialized ATN and Java's results, from
// experiments/ref/LexerAtnSimulatorEdgeCheck.java (LexerInterpreter with the same action and
// predicate as EdgeLexer). The paths DLexer.g4 doesn't reach: a rule call into a fragment
// (closure pops a non-empty context, and the action in the called rule is ignored), a
// non-greedy loop that reaches accept while another rule goes on (nxe, nxez), a speculative
// predicate that reads the text, line and column (true on line 1, so the state whose edge it
// suppressed is found again on the second pqz; false on line 2, so pqz is an ID), `more` over
// a cached start state (#ab), the same text again over the DFA, and a third pass that starts
// in mode 1.
final int[] eLexerATN = [4, 0, 11, 85, 6, -1, 6, -1, 2, 0, 7, 0, 2, 1, 7, 1, 2, 2, 7, 2, 2, 3, 7, 3, 2, 4, 7, 4, 2, 5, 7, 5, 2, 6, 7, 6, 2, 7, 7, 7, 2, 8, 7, 8, 2, 9, 7, 9, 2, 10, 7, 10, 2, 11, 7, 11, 1, 0, 1, 0, 1, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 2, 1, 2, 5, 2, 36, 8, 2, 10, 2, 12, 2, 39, 9, 2, 1, 2, 1, 2, 1, 3, 1, 3, 1, 3, 1, 3, 1, 3, 1, 4, 1, 4, 1, 4, 1, 4, 1, 4, 1, 5, 1, 5, 1, 5, 1, 5, 1, 6, 4, 6, 58, 8, 6, 11, 6, 12, 6, 59, 1, 7, 4, 7, 63, 8, 7, 11, 7, 12, 7, 64, 1, 7, 1, 7, 1, 8, 1, 8, 1, 8, 1, 8, 1, 9, 1, 9, 1, 9, 1, 9, 1, 10, 4, 10, 78, 8, 10, 11, 10, 12, 10, 79, 1, 11, 1, 11, 1, 11, 1, 11, 1, 37, 0, 12, 2, 1, 4, 0, 6, 2, 8, 3, 10, 4, 12, 11, 14, 5, 16, 6, 18, 7, 20, 8, 22, 9, 24, 10, 2, 0, 1, 3, 1, 0, 97, 122, 2, 0, 10, 10, 32, 32, 1, 0, 48, 57, 86, 0, 2, 1, 0, 0, 0, 0, 6, 1, 0, 0, 0, 0, 8, 1, 0, 0, 0, 0, 10, 1, 0, 0, 0, 0, 12, 1, 0, 0, 0, 0, 14, 1, 0, 0, 0, 0, 16, 1, 0, 0, 0, 0, 18, 1, 0, 0, 0, 1, 20, 1, 0, 0, 0, 1, 22, 1, 0, 0, 0, 1, 24, 1, 0, 0, 0, 2, 26, 1, 0, 0, 0, 4, 29, 1, 0, 0, 0, 6, 33, 1, 0, 0, 0, 8, 42, 1, 0, 0, 0, 10, 47, 1, 0, 0, 0, 12, 52, 1, 0, 0, 0, 14, 57, 1, 0, 0, 0, 16, 62, 1, 0, 0, 0, 18, 68, 1, 0, 0, 0, 20, 72, 1, 0, 0, 0, 22, 77, 1, 0, 0, 0, 24, 81, 1, 0, 0, 0, 26, 27, 5, 102, 0, 0, 27, 28, 3, 4, 1, 0, 28, 3, 1, 0, 0, 0, 29, 30, 5, 114, 0, 0, 30, 31, 6, 1, 0, 0, 31, 32, 5, 115, 0, 0, 32, 5, 1, 0, 0, 0, 33, 37, 5, 110, 0, 0, 34, 36, 9, 0, 0, 0, 35, 34, 1, 0, 0, 0, 36, 39, 1, 0, 0, 0, 37, 38, 1, 0, 0, 0, 37, 35, 1, 0, 0, 0, 38, 40, 1, 0, 0, 0, 39, 37, 1, 0, 0, 0, 40, 41, 5, 101, 0, 0, 41, 7, 1, 0, 0, 0, 42, 43, 5, 110, 0, 0, 43, 44, 5, 120, 0, 0, 44, 45, 5, 101, 0, 0, 45, 46, 5, 122, 0, 0, 46, 9, 1, 0, 0, 0, 47, 48, 5, 112, 0, 0, 48, 49, 5, 113, 0, 0, 49, 50, 4, 4, 0, 0, 50, 51, 5, 122, 0, 0, 51, 11, 1, 0, 0, 0, 52, 53, 5, 35, 0, 0, 53, 54, 1, 0, 0, 0, 54, 55, 6, 5, 1, 0, 55, 13, 1, 0, 0, 0, 56, 58, 7, 0, 0, 0, 57, 56, 1, 0, 0, 0, 58, 59, 1, 0, 0, 0, 59, 57, 1, 0, 0, 0, 59, 60, 1, 0, 0, 0, 60, 15, 1, 0, 0, 0, 61, 63, 7, 1, 0, 0, 62, 61, 1, 0, 0, 0, 63, 64, 1, 0, 0, 0, 64, 62, 1, 0, 0, 0, 64, 65, 1, 0, 0, 0, 65, 66, 1, 0, 0, 0, 66, 67, 6, 7, 2, 0, 67, 17, 1, 0, 0, 0, 68, 69, 5, 91, 0, 0, 69, 70, 1, 0, 0, 0, 70, 71, 6, 8, 3, 0, 71, 19, 1, 0, 0, 0, 72, 73, 5, 93, 0, 0, 73, 74, 1, 0, 0, 0, 74, 75, 6, 9, 4, 0, 75, 21, 1, 0, 0, 0, 76, 78, 7, 2, 0, 0, 77, 76, 1, 0, 0, 0, 78, 79, 1, 0, 0, 0, 79, 77, 1, 0, 0, 0, 79, 80, 1, 0, 0, 0, 80, 23, 1, 0, 0, 0, 81, 82, 5, 32, 0, 0, 82, 83, 1, 0, 0, 0, 83, 84, 6, 11, 2, 0, 84, 25, 1, 0, 0, 0, 6, 0, 1, 37, 59, 64, 79, 5, 1, 1, 0, 3, 0, 0, 6, 0, 0, 5, 1, 0, 4, 0, 0];

// A lexer for ELexer.g4 that records its actions and predicates, as the Java check's
// LexerInterpreter subclass does. Its predicate is false on line 2.
class EdgeLexer {
    *Lexer;

    BaseLexer base;
    string[] log = [];

    function init(CharStream input) {
        self.base = newBaseLexer(input);
        self.base.virt = self;
    }

    public function nextToken() returns Token => self.base.nextToken();
    public function skip() => self.base.skip();
    public function more() => self.base.more();
    public function getLine() returns int => self.base.getLine();
    public function getCharPositionInLine() returns int => self.base.getCharPositionInLine();
    public function getInputStream() returns CharStream? => self.base.getInputStream();
    public function getSourceName() returns string => self.base.getSourceName();
    public function setTokenFactory(TokenFactory factory) => self.base.setTokenFactory(factory);
    public function getTokenFactory() returns TokenFactory => self.base.getTokenFactory();
    public function getLiteralNames() returns string[]? => self.base.getLiteralNames();
    public function getSymbolicNames() returns string[]? => self.base.getSymbolicNames();
    public function getRuleNames() returns string[]? => self.base.getRuleNames();
    public function precpred(RuleContext? localctx, int precedence) returns boolean => self.base.precpred(localctx, precedence);
    public function getState() returns int => self.base.getState();
    public function setState(int v) => self.base.setState(v);
    public function addErrorListener(ErrorListener 'listener) => self.base.addErrorListener('listener);
    public function removeErrorListeners() => self.base.removeErrorListeners();
    public function getATN() returns ATN? => self.base.getATN();
    public function getErrorListenerDispatch() returns ErrorListener => self.base.getErrorListenerDispatch();
    public function hasError() returns boolean => self.base.hasError();
    public function getError() returns RecognitionException? => self.base.getError();
    public function setError(RecognitionException? err) => self.base.setError(err);
    public function emit() returns Token => self.base.emit();
    public function setChannel(int v) => self.base.setChannel(v);
    public function pushMode(int m) => self.base.pushMode(m);
    public function popMode() returns int => self.base.popMode();
    public function setType(int t) => self.base.setType(t);
    public function setMode(int m) => self.base.setMode(m);

    public function action(RuleContext? _localctx, int ruleIndex, int actionIndex) {
        self.log.push("action " + ruleIndex.toString() + " " + actionIndex.toString());
    }

    public function sempred(RuleContext? _localctx, int ruleIndex, int actionIndex) returns boolean {
        self.log.push("pred " + ruleIndex.toString() + " " + actionIndex.toString() + " text=" + self.base.getText()
            + " line=" + self.getLine().toString() + " col=" + self.getCharPositionInLine().toString());
        return self.getLine() != 2;
    }
}

final string[] eLexerPass1 = [
    "pred 4 0 text=pq line=1 col=15",
    "pred 4 0 text=pq line=1 col=19",
    "pred 4 0 text=pq line=2 col=2",
    "[@-1,0:2='frs',<1>,1:0]",
    "[@-1,4:6='nxe',<2>,1:4]",
    "[@-1,8:11='nxez',<3>,1:8]",
    "[@-1,13:15='pqz',<4>,1:13]",
    "[@-1,17:19='pqz',<4>,1:17]",
    "[@-1,21:23='#ab',<5>,1:21]",
    "[@-1,25:25='[',<7>,1:25]",
    "[@-1,26:27='12',<9>,1:26]",
    "[@-1,29:30='34',<9>,1:29]",
    "[@-1,31:31=']',<8>,1:31]",
    "[@-1,33:33='x',<5>,1:33]",
    "[@-1,35:37='pqz',<5>,2:0]",
    "[@-1,39:41='#cd',<5>,2:4]",
    "line 2 col 7",
    "dfa 0",
    "s0-'",
    "'->:s4=>6",
    "s0-' '->:s4=>6",
    "s0-'#'->:s12=>11",
    "s0-'['->:s14=>7",
    "s0-'a'->:s13=>5",
    "s0-'c'->:s13=>5",
    "s0-'f'->:s1=>5",
    "s0-'n'->:s5=>5",
    "s0-'p'->:s9=>5",
    "s0-'x'->:s13=>5",
    ":s1=>5-'r'->:s2=>5",
    ":s2=>5-'s'->:s3=>1",
    ":s5=>5-'x'->:s6=>5",
    ":s6=>5-'e'->:s7=>2",
    ":s7=>2-'z'->:s8=>3",
    ":s10=>5-'z'->:s11=>4",
    ":s13=>5-'b'->:s13=>5",
    ":s13=>5-'d'->:s13=>5",
    ":s13=>5-'z'->:s13=>5",
    "state 0 10->4 32->4 35->12 91->14 97->13 99->13 102->1 110->5 112->9 120->13",
    "state 1 accept 5 114->2",
    "state 2 accept 5 115->3",
    "state 3 accept 1 32->2147483647",
    "state 4 accept 6 actions 35->2147483647 91->2147483647 110->2147483647 112->2147483647 120->2147483647",
    "state 5 accept 5 120->6",
    "state 6 accept 5 101->7",
    "state 7 accept 2 32->2147483647 122->8",
    "state 8 accept 3 32->2147483647",
    "state 9 accept 5",
    "state 10 accept 5 122->11",
    "state 11 accept 4 32->2147483647",
    "state 12 accept 11 actions 97->2147483647 99->2147483647",
    "state 13 accept 5 10->2147483647 32->2147483647 98->13 100->13 122->13",
    "state 14 accept 7 actions 49->2147483647",
    "dfa 1",
    "s0-' '->:s2=>10",
    "s0-'1'->:s1=>9",
    "s0-'3'->:s1=>9",
    "s0-']'->:s3=>8",
    ":s1=>9-'2'->:s1=>9",
    ":s1=>9-'4'->:s1=>9",
    "state 0 32->2 49->1 51->1 93->3",
    "state 1 accept 9 32->2147483647 50->1 52->1 93->2147483647",
    "state 2 accept 10 actions 51->2147483647",
    "state 3 accept 8 actions 32->2147483647"
];

final string[] eLexerPass2 = [
    "pred 4 0 text=pq line=1 col=15",
    "pred 4 0 text=pq line=1 col=19",
    "pred 4 0 text=pq line=2 col=2",
    "[@-1,0:2='frs',<1>,1:0]",
    "[@-1,4:6='nxe',<2>,1:4]",
    "[@-1,8:11='nxez',<3>,1:8]",
    "[@-1,13:15='pqz',<4>,1:13]",
    "[@-1,17:19='pqz',<4>,1:17]",
    "[@-1,21:23='#ab',<5>,1:21]",
    "[@-1,25:25='[',<7>,1:25]",
    "[@-1,26:27='12',<9>,1:26]",
    "[@-1,29:30='34',<9>,1:29]",
    "[@-1,31:31=']',<8>,1:31]",
    "[@-1,33:33='x',<5>,1:33]",
    "[@-1,35:37='pqz',<5>,2:0]",
    "[@-1,39:41='#cd',<5>,2:4]",
    "line 2 col 7",
    "dfa 0",
    "s0-'",
    "'->:s4=>6",
    "s0-' '->:s4=>6",
    "s0-'#'->:s12=>11",
    "s0-'['->:s14=>7",
    "s0-'a'->:s13=>5",
    "s0-'c'->:s13=>5",
    "s0-'f'->:s1=>5",
    "s0-'n'->:s5=>5",
    "s0-'p'->:s9=>5",
    "s0-'x'->:s13=>5",
    ":s1=>5-'r'->:s2=>5",
    ":s2=>5-'s'->:s3=>1",
    ":s5=>5-'x'->:s6=>5",
    ":s6=>5-'e'->:s7=>2",
    ":s7=>2-'z'->:s8=>3",
    ":s10=>5-'z'->:s11=>4",
    ":s13=>5-'b'->:s13=>5",
    ":s13=>5-'d'->:s13=>5",
    ":s13=>5-'z'->:s13=>5",
    "state 0 10->4 32->4 35->12 91->14 97->13 99->13 102->1 110->5 112->9 120->13",
    "state 1 accept 5 114->2",
    "state 2 accept 5 115->3",
    "state 3 accept 1 32->2147483647",
    "state 4 accept 6 actions 35->2147483647 91->2147483647 110->2147483647 112->2147483647 120->2147483647",
    "state 5 accept 5 120->6",
    "state 6 accept 5 101->7",
    "state 7 accept 2 32->2147483647 122->8",
    "state 8 accept 3 32->2147483647",
    "state 9 accept 5",
    "state 10 accept 5 122->11",
    "state 11 accept 4 32->2147483647",
    "state 12 accept 11 actions 97->2147483647 99->2147483647",
    "state 13 accept 5 10->2147483647 32->2147483647 98->13 100->13 122->13",
    "state 14 accept 7 actions 49->2147483647",
    "dfa 1",
    "s0-' '->:s2=>10",
    "s0-'1'->:s1=>9",
    "s0-'3'->:s1=>9",
    "s0-']'->:s3=>8",
    ":s1=>9-'2'->:s1=>9",
    ":s1=>9-'4'->:s1=>9",
    "state 0 32->2 49->1 51->1 93->3",
    "state 1 accept 9 32->2147483647 50->1 52->1 93->2147483647",
    "state 2 accept 10 actions 51->2147483647",
    "state 3 accept 8 actions 32->2147483647"
];

final string[] eLexerPass3 = [
    "[@-1,0:1='99',<9>,1:0]",
    "[@-1,2:2=']',<8>,1:2]",
    "[@-1,4:5='fr',<5>,1:4]",
    "line 1 col 6",
    "dfa 0",
    "s0-'",
    "'->:s4=>6",
    "s0-' '->:s4=>6",
    "s0-'#'->:s12=>11",
    "s0-'['->:s14=>7",
    "s0-'a'->:s13=>5",
    "s0-'c'->:s13=>5",
    "s0-'f'->:s1=>5",
    "s0-'n'->:s5=>5",
    "s0-'p'->:s9=>5",
    "s0-'x'->:s13=>5",
    ":s1=>5-'r'->:s2=>5",
    ":s2=>5-'s'->:s3=>1",
    ":s5=>5-'x'->:s6=>5",
    ":s6=>5-'e'->:s7=>2",
    ":s7=>2-'z'->:s8=>3",
    ":s10=>5-'z'->:s11=>4",
    ":s13=>5-'b'->:s13=>5",
    ":s13=>5-'d'->:s13=>5",
    ":s13=>5-'z'->:s13=>5",
    "state 0 10->4 32->4 35->12 91->14 97->13 99->13 102->1 110->5 112->9 120->13",
    "state 1 accept 5 114->2",
    "state 2 accept 5 115->3",
    "state 3 accept 1 32->2147483647",
    "state 4 accept 6 actions 35->2147483647 91->2147483647 102->2147483647 110->2147483647 112->2147483647 120->2147483647",
    "state 5 accept 5 120->6",
    "state 6 accept 5 101->7",
    "state 7 accept 2 32->2147483647 122->8",
    "state 8 accept 3 32->2147483647",
    "state 9 accept 5",
    "state 10 accept 5 122->11",
    "state 11 accept 4 32->2147483647",
    "state 12 accept 11 actions 97->2147483647 99->2147483647",
    "state 13 accept 5 10->2147483647 32->2147483647 98->13 100->13 122->13",
    "state 14 accept 7 actions 49->2147483647",
    "dfa 1",
    "s0-' '->:s2=>10",
    "s0-'1'->:s1=>9",
    "s0-'3'->:s1=>9",
    "s0-'9'->:s1=>9",
    "s0-']'->:s3=>8",
    ":s1=>9-'2'->:s1=>9",
    ":s1=>9-'4'->:s1=>9",
    ":s1=>9-'9'->:s1=>9",
    "state 0 32->2 49->1 51->1 57->1 93->3",
    "state 1 accept 9 32->2147483647 50->1 52->1 57->1 93->2147483647",
    "state 2 accept 10 actions 51->2147483647",
    "state 3 accept 8 actions 32->2147483647"
];

@test:Config {}
function lexerATNSimulatorEdgeCasesMatchJava() {
    ATN atn = newATNDeserializer(()).deserialize(eLexerATN);
    string text = "frs nxe nxez pqz pqz #ab [12 34] x\npqz #cd";
    EdgeLexer lexer = new (newInputStream(text));
    LexerATNSimulator sim = newLexerATNSimulator(lexer, atn, dLexerDecisionToDFA(atn), newPredictionContextCache());
    lexer.base.interpreter = sim;
    lexer.removeErrorListeners();
    lexer.addErrorListener(new RecordingListener("l", lexer.log));
    test:assertEquals(lexerSimPass(lexer.base, sim, lexer.log), eLexerPass1);

    lexer.log.removeAll();
    lexer.base.setInputStream(newInputStream(text));
    test:assertEquals(lexerSimPass(lexer.base, sim, lexer.log), eLexerPass2);

    lexer.log.removeAll();
    lexer.base.setInputStream(newInputStream("99] fr"));
    lexer.pushMode(1);
    test:assertEquals(lexerSimPass(lexer.base, sim, lexer.log), eLexerPass3);
}
