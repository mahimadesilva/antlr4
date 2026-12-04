import ballerina/test;

// The lock decision (PORTING.md section 8, decided 2026-12-04; D188 to D192): the regions
// that Java guards with synchronized (dfa.states), synchronized (state) and
// synchronized (sharedContextCache) are locked methods of the DFA, the DFAState and the
// PredictionContextCache. These tests run two strands in parallel and check that no update
// is lost (E57).

// inParallel runs f1 and f2 on two strands that run in parallel. `@strand {thread: "any"}`
// is the only way to get parallel strands in non-isolated code (E20, E57b); the compiler
// warns that the annotation will be deprecated. These two WARNING lines are the one allowed
// exception to the no-WARNING check (decided 2026-12-04).
function inParallel(function () f1, function () f2) returns error? {
    future<()> a = @strand {thread: "any"} start f1();
    future<()> b = @strand {thread: "any"} start f2();
    check wait a;
    check wait b;
}

// Two lexer simulators that share one DFA add distinct states to it. The DFA's locked method
// excludes the two adds, as Java's synchronized (dfa.states) does, so no state is lost and
// the state numbers are 0 to n-1. Without any lock about 5900 of 6000 states (at 3000 per
// strand) were lost or numbered twice; before the lock decision the statement in the simulator's
// method already excluded them, because it reached module variables through DFA.get and put (E57).
const int lockTestStatesPerStrand = 30000;

function lockTestState(int n) returns BasicState {
    BasicState s = newBasicState();
    s.setStateNumber(n);
    return s;
}

function addLexerDFAStates(LexerATNSimulator sim, BasicState[] states, int first, int count) {
    foreach int i in first ..< first + count {
        ATNConfigSet configs = newOrderedATNConfigSet();
        _ = configs.add(newLexerATNConfig6(states[i], 1, BasePredictionContextEMPTY), ());
        _ = sim.addDFAState(configs, true);
    }
}

@test:Config {}
function twoLexerSimulatorsAddToOneDFAWithoutLosingStates() returns error? {
    int n = lockTestStatesPerStrand;
    BasicState[] states = [];
    foreach int i in 0 ..< 2 * n {
        states.push(lockTestState(i));
    }
    ATN atn = newATN(ATNTypeLexer, 0);
    DFA[] dfas = [newDFA((), 0)];
    LexerATNSimulator a = newLexerATNSimulator((), atn, dfas, ());
    LexerATNSimulator b = newLexerATNSimulator((), atn, dfas, ());

    check inParallel(() => addLexerDFAStates(a, states, 0, n), () => addLexerDFAStates(b, states, n, n));

    DFAState[] sorted = dfas[0].sortedStates();
    test:assertEquals(dfas[0].len(), 2 * n, "states lost");
    test:assertEquals(sorted.length(), 2 * n, "states lost");
    foreach int i in 0 ..< sorted.length() {
        test:assertEquals(sorted[i].stateNumber, i, "state numbers not 0 to n-1");
    }
}

// One state: DFA.setPrecedenceStartState grows and writes a precedence DFA's s0.edges
// (Java's synchronized (s0)) while a simulator's addDFAEdge writes edges of the same state
// (Java's synchronized (from)). Both are s0's locked methods, so no write is lost. Before
// the lock decision the first locked the DFA and the second the module variables it read,
// so they did not exclude each other: 111 to 114 of the 3128 writes were lost in each of
// three runs.
const int lockTestGrowths = 3000;
const int lockTestRounds = 20;

function growPrecedenceEdges(DFA dfa, DFAState startState, int first, int count) {
    foreach int p in first ..< first + count {
        dfa.setPrecedenceStartState(p, startState);
    }
}

function writeLexerEdges(LexerATNSimulator sim, DFAState 'from, DFAState[] lastWritten) {
    foreach int r in 0 ..< lockTestRounds {
        foreach int tk in 0 ..< lastWritten.length() {
            DFAState to = newDFAState(r, ());
            _ = sim.addDFAEdge('from, tk, to, ());
            lastWritten[tk] = to;
        }
    }
}

@test:Config {}
function precedenceStartStateAndEdgeWritesOnOneStateExclude() returns error? {
    StarLoopEntryState entry = newStarLoopEntryState();
    entry.precedenceRuleDecision = true;
    DFA dfa = newDFA(entry, 0);
    DFAState s0 = <DFAState>dfa.getS0();
    DFAState startState = newDFAState(7, ());
    LexerATNSimulator sim = newLexerATNSimulator((), newATN(ATNTypeLexer, 0), [dfa], ());
    DFAState[] lastWritten = [];
    foreach int tk in 0 ..< LexerATNSimulatorMaxDFAEdge - LexerATNSimulatorMinDFAEdge + 1 {
        lastWritten.push(startState);
    }
    int first = 1000;

    check inParallel(() => growPrecedenceEdges(dfa, startState, first, lockTestGrowths),
            () => writeLexerEdges(sim, s0, lastWritten));

    int lost = 0;
    foreach int tk in 0 ..< lastWritten.length() {
        if s0.getIthEdge(tk) !== lastWritten[tk] {
            lost += 1;
        }
    }
    foreach int p in first ..< first + lockTestGrowths {
        if s0.getIthEdge(p) !== startState {
            lost += 1;
        }
    }
    test:assertEquals(lost, 0, "edge writes lost");
}

// File 48: two parser simulators that share one DFA add distinct states to it through
// ParserATNSimulator.addDFAState, the DFA's locked method addParserDFAState (Java's
// synchronized (dfa.states)).
function addParserDFAStates(ParserATNSimulator sim, DFA dfa, BasicState[] states, int first, int count) {
    foreach int i in first ..< first + count {
        ATNConfigSet configs = newATNConfigSet(false);
        _ = configs.add(newATNConfig6(states[i], 1, BasePredictionContextEMPTY), ());
        _ = sim.addDFAState(dfa, newDFAState(-1, configs));
    }
}

@test:Config {}
function twoParserSimulatorsAddToOneDFAWithoutLosingStates() returns error? {
    int n = lockTestStatesPerStrand;
    BasicState[] states = [];
    foreach int i in 0 ..< 2 * n {
        states.push(lockTestState(i));
    }
    ATN atn = newATN(ATNTypeParser, 0);
    DFA[] dfas = [newDFA((), 0)];
    ParserATNSimulator a = newParserATNSimulator((), atn, dfas, ());
    ParserATNSimulator b = newParserATNSimulator((), atn, dfas, ());

    check inParallel(() => addParserDFAStates(a, dfas[0], states, 0, n), () => addParserDFAStates(b, dfas[0], states, n, n));

    DFAState[] sorted = dfas[0].sortedStates();
    test:assertEquals(dfas[0].len(), 2 * n, "states lost");
    test:assertEquals(sorted.length(), 2 * n, "states lost");
    foreach int i in 0 ..< sorted.length() {
        test:assertEquals(sorted[i].stateNumber, i, "state numbers not 0 to n-1");
        test:assertTrue(sorted[i].configs.readOnly);
    }
}

// File 48: DFA.setPrecedenceStartState against ParserATNSimulator.addDFAEdge on one state
// (Java's synchronized (s0) and synchronized (from)); both are s0's locked methods.
const int lockTestParserMaxTokenType = 127;

function writeParserEdges(ParserATNSimulator sim, DFA dfa, DFAState 'from, BasicState[] states, DFAState[] lastWritten) {
    foreach int r in 0 ..< lockTestRounds {
        foreach int i in 0 ..< lastWritten.length() {
            ATNConfigSet configs = newATNConfigSet(false);
            _ = configs.add(newATNConfig6(states[r * lastWritten.length() + i], 1, BasePredictionContextEMPTY), ());
            // edge t+1 for the token t = i - 1
            DFAState? to = sim.addDFAEdge(dfa, 'from, i - 1, newDFAState(-1, configs));
            lastWritten[i] = <DFAState>to;
        }
    }
}

@test:Config {}
function precedenceStartStateAndParserEdgeWritesOnOneStateExclude() returns error? {
    StarLoopEntryState entry = newStarLoopEntryState();
    entry.precedenceRuleDecision = true;
    DFA dfa = newDFA(entry, 0);
    DFAState s0 = <DFAState>dfa.getS0();
    DFAState startState = newDFAState(7, ());
    ParserATNSimulator sim = newParserATNSimulator((), newATN(ATNTypeParser, lockTestParserMaxTokenType), [dfa], ());
    DFAState[] lastWritten = [];
    foreach int i in 0 ..< lockTestParserMaxTokenType + 2 {
        lastWritten.push(startState);
    }
    BasicState[] states = [];
    foreach int i in 0 ..< lockTestRounds * lastWritten.length() {
        states.push(lockTestState(i));
    }
    int first = 1000;

    check inParallel(() => growPrecedenceEdges(dfa, startState, first, lockTestGrowths),
            () => writeParserEdges(sim, dfa, s0, states, lastWritten));

    int lost = 0;
    foreach int i in 0 ..< lastWritten.length() {
        if s0.getIthEdge(i) !== lastWritten[i] {
            lost += 1;
        }
    }
    foreach int p in first ..< first + lockTestGrowths {
        if s0.getIthEdge(p) !== startState {
            lost += 1;
        }
    }
    test:assertEquals(lost, 0, "edge writes lost");
}

// The locked methods on one strand: what each returns and changes.
@test:Config {}
function lockedMethodsOnOneStrand() {
    DFAState s = newDFAState(1, ());
    test:assertTrue(s.getEdgeLocked(0) is ());
    DFAState t = newDFAState(2, ());
    s.setEdgeLocked(3, t, 5);
    test:assertEquals(s.numEdges(), 5);
    test:assertTrue(s.getEdgeLocked(3) === t);
    test:assertTrue(s.getEdgeLocked(2) is ());
    test:assertTrue(s.getEdgeLocked(5) is ());
    // setEdgeLocked allocates only when there are no edges
    s.setEdgeLocked(0, t, 9);
    test:assertEquals(s.numEdges(), 5);
    test:assertTrue(s.setPrecedenceEdgeLocked(6, t));
    test:assertEquals(s.numEdges(), 7);
    test:assertTrue(s.getEdgeLocked(3) === t);
    test:assertFalse(s.setPrecedenceEdgeLocked(1, t));
    test:assertTrue(s.getEdgeLocked(1) === t);

    DFA dfa = newDFA((), 0);
    test:assertTrue(dfa.getS0Locked() is ());
    dfa.setS0Locked(s);
    test:assertTrue(dfa.getS0Locked() === s);
    dfa.setS0Locked(());
    test:assertTrue(dfa.getS0Locked() is ());
    ATNConfigSet configs = newOrderedATNConfigSet();
    _ = configs.add(newLexerATNConfig6(lockTestState(4), 1, BasePredictionContextEMPTY), ());
    DFAState d = dfa.addLexerDFAState(newDFAState(-1, configs), configs, false);
    test:assertEquals(d.stateNumber, 0);
    test:assertTrue(configs.readOnly);
    test:assertTrue(dfa.getS0Locked() === d);
    ATNConfigSet same = newOrderedATNConfigSet();
    _ = same.add(newLexerATNConfig6(lockTestState(4), 1, BasePredictionContextEMPTY), ());
    test:assertTrue(dfa.addLexerDFAState(newDFAState(-1, same), same, true) === d);
    test:assertFalse(same.readOnly);
    test:assertEquals(dfa.len(), 1);

    PredictionContextCache cache = newPredictionContextCache();
    test:assertTrue(cache.getCachedContextLocked(BasePredictionContextEMPTY) === BasePredictionContextEMPTY);
    PredictionContext p = singletonBasePredictionContextCreate(BasePredictionContextEMPTY, 5);
    test:assertTrue(cache.getCachedContextLocked(p) === p);
    test:assertEquals(cache.length(), 1);
    PredictionContext p2 = singletonBasePredictionContextCreate(BasePredictionContextEMPTY, 5);
    test:assertTrue(cache.getCachedContextLocked(p2) === p);
}
