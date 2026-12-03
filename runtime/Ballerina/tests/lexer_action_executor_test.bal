import ballerina/test;

// A lexer action that records the input position when it runs.
class RecordingAction {
    *LexerAction;

    boolean positionDependent;
    int[] seen;

    function init(boolean positionDependent, int[] seen) {
        self.positionDependent = positionDependent;
        self.seen = seen;
    }

    function getActionType() returns int => LexerActionTypeCustom;

    function getIsPositionDependent() returns boolean => self.positionDependent;

    function execute(Lexer lexer) {
        self.seen.push((<CharStream>lexer.getInputStream()).index());
    }

    public function hash() returns int => 0;

    public function 'equals(LexerAction other) returns boolean => self === other;
}

// Expected values from experiments/ref/LexerActionExecutorCheck.java (Java's LexerActionExecutor).
@test:Config {}
function lexerActionExecutorHashesLikeJava() {
    LexerActionExecutor e1 = newLexerActionExecutor([LexerSkipActionINSTANCE, newLexerTypeAction(5)]);
    test:assertEquals(e1.hash(), -1381723584);
    test:assertEquals(newLexerActionExecutor([]).hash(), 0);
    // K97: Go's nil gives an empty executor
    test:assertEquals(newLexerActionExecutor(()).hash(), 0);

    LexerActionExecutor a1 = lexerActionExecutorappend((), newLexerCustomAction(1, 4));
    test:assertEquals(a1.hash(), 1258704673);
    // K4: append copies, so e1 keeps its two actions
    LexerActionExecutor a2 = lexerActionExecutorappend(e1, newLexerChannelAction(2));
    test:assertEquals(a2.hash(), -374307435);
    test:assertEquals(a2.lexerActions.length(), 3);
    test:assertEquals(e1.lexerActions.length(), 2);

    LexerActionExecutor a3 = lexerActionExecutorappend(a1, newLexerTypeAction(3));
    LexerActionExecutor f = a3.fixOffsetBeforeMatch(3);
    test:assertEquals(f.hash(), 1066356807);
    test:assertFalse(f === a3);
    test:assertTrue(f.lexerActions[0] is LexerIndexedCustomAction);
    test:assertTrue(f.lexerActions[1] is LexerTypeAction);
    test:assertTrue(a3.lexerActions[0] is LexerCustomAction);
    test:assertTrue(f.fixOffsetBeforeMatch(5) === f);
    test:assertTrue(e1.fixOffsetBeforeMatch(2) === e1);

    test:assertTrue(e1.'equals(newLexerActionExecutor([LexerSkipActionINSTANCE, newLexerTypeAction(5)])));
    test:assertFalse(e1.'equals(newLexerActionExecutor([LexerSkipActionINSTANCE, newLexerTypeAction(6)])));
    test:assertFalse(e1.'equals(newLexerActionExecutor([LexerSkipActionINSTANCE])));
    test:assertFalse(e1.'equals(()));
    test:assertFalse(e1.'equals("x"));
    test:assertTrue(f.'equals(a3.fixOffsetBeforeMatch(3)));
    test:assertFalse(f.'equals(a3.fixOffsetBeforeMatch(4)));
}

// The positions follow Java's execute: an indexed action runs at start + offset, a
// position-dependent one at the stop index, another one where the input is, and the
// input returns to the stop index when the last seek left it elsewhere.
@test:Config {}
function lexerActionExecutorSeeksLikeJava() {
    var [lexer, _, input] = fakeLexer("abcdef");
    int[] seen = [];
    RecordingAction dependent = new (true, seen);
    RecordingAction plain = new (false, seen);

    input.seek(5);
    newLexerActionExecutor([newLexerIndexedCustomAction(2, dependent), dependent, plain]).execute(lexer, input, 1);
    test:assertEquals(seen, [3, 5, 5]);
    test:assertEquals(input.index(), 5);

    seen.removeAll();
    newLexerActionExecutor([newLexerIndexedCustomAction(1, dependent)]).execute(lexer, input, 1);
    test:assertEquals(seen, [2]);
    test:assertEquals(input.index(), 5);

    seen.removeAll();
    newLexerActionExecutor([newLexerIndexedCustomAction(0, dependent), plain]).execute(lexer, input, 1);
    test:assertEquals(seen, [1, 1]);
    test:assertEquals(input.index(), 5);

    // fixOffsetBeforeMatch wraps only position-dependent actions that aren't indexed yet
    LexerActionExecutor fixed = newLexerActionExecutor([dependent, plain]).fixOffsetBeforeMatch(4);
    test:assertTrue(fixed.lexerActions[0] is LexerIndexedCustomAction);
    test:assertTrue(fixed.lexerActions[1] === plain);
    seen.removeAll();
    fixed.execute(lexer, input, 1);
    test:assertEquals(seen, [5, 5]);
}

// Expected values from experiments/ref/LexerEdgeCheck.java (Java's LexerActionExecutor).
@test:Config {}
function lexerActionExecutorEdgeCasesMatchJava() {
    var [lexer, _, input] = fakeLexer("abcdef");
    int[] seen = [];
    RecordingAction dependent = new (true, seen);

    // two indexed actions: the input returns to the stop index after the last one
    input.seek(5);
    newLexerActionExecutor([newLexerIndexedCustomAction(1, dependent), newLexerIndexedCustomAction(3, dependent)]).execute(lexer, input, 1);
    test:assertEquals(seen, [2, 4]);
    test:assertEquals(input.index(), 5);

    // the last indexed action lands on the stop index, so no final seek is needed
    seen.removeAll();
    newLexerActionExecutor([newLexerIndexedCustomAction(1, dependent), newLexerIndexedCustomAction(4, dependent)]).execute(lexer, input, 1);
    test:assertEquals(seen, [2, 5]);
    test:assertEquals(input.index(), 5);

    // fixOffsetBeforeMatch on a partly indexed executor keeps the earlier offset
    LexerCustomAction c1 = newLexerCustomAction(1, 0);
    LexerCustomAction c2 = newLexerCustomAction(2, 1);
    LexerActionExecutor part = lexerActionExecutorappend(newLexerActionExecutor([c1]).fixOffsetBeforeMatch(2), c2);
    LexerActionExecutor full = part.fixOffsetBeforeMatch(5);
    test:assertEquals(full.hash(), 709486968);
    test:assertEquals((<LexerIndexedCustomAction>full.lexerActions[0]).offset, 2);
    test:assertEquals((<LexerIndexedCustomAction>full.lexerActions[1]).offset, 5);
    test:assertTrue(part.lexerActions[1] === c2);
    test:assertEquals(part.hash(), -1561007905);
}
