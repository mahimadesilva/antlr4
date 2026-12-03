import ballerina/test;

// Expected values from experiments/ref/LexerActionCheck.java (Java's lexer actions).
@test:Config {}
function lexerActionsHashAndPrintLikeJava() {
    LexerCustomAction custom = newLexerCustomAction(1, 4);
    LexerIndexedCustomAction indexed = newLexerIndexedCustomAction(6, newLexerCustomAction(1, 4));
    [string, LexerAction, int, boolean, int, string?][] cases = [
        ["skip", LexerSkipActionINSTANCE, 6, false, -975490194, "skip"],
        ["more", LexerMoreActionINSTANCE, 3, false, 847579505, "more"],
        ["popMode", LexerPopModeActionINSTANCE, 4, false, 1889779975, "popMode"],
        // K25: Java's type(N)
        ["type", newLexerTypeAction(5), 7, false, -1888225975, "type(5)"],
        ["pushMode", newLexerPushModeAction(2), 5, false, -1151278838, "pushMode(2)"],
        ["mode", newLexerModeAction(3), 2, false, 700705772, "mode(3)"],
        ["channel", newLexerChannelAction(-7), 0, false, -623540716, "channel(-7)"],
        ["custom", custom, 1, true, -1566442950, ()],
        // K13: an indexed action is position dependent
        ["indexed", indexed, 1, true, 688415719, ()]
    ];
    foreach var [name, a, actionType, pd, hash, str] in cases {
        test:assertEquals(a.getActionType(), actionType, name);
        test:assertEquals(a.getIsPositionDependent(), pd, name);
        test:assertEquals(a.hash(), hash, name);
        if str !is () {
            test:assertEquals(sprint(a), str, name);
        }
    }
}

@test:Config {}
function lexerActionsCompareLikeJava() {
    test:assertTrue(newLexerTypeAction(5).'equals(newLexerTypeAction(5)));
    test:assertFalse(newLexerTypeAction(5).'equals(newLexerTypeAction(6)));
    // distinct classes: a mode action is not a push-mode action with the same mode
    test:assertFalse(newLexerModeAction(3).'equals(newLexerPushModeAction(3)));
    test:assertFalse(newLexerPushModeAction(3).'equals(newLexerModeAction(3)));
    test:assertTrue(newLexerChannelAction(2).'equals(newLexerChannelAction(2)));
    test:assertFalse(newLexerChannelAction(2).'equals(newLexerTypeAction(2)));
    test:assertTrue(newLexerCustomAction(1, 4).'equals(newLexerCustomAction(1, 4)));
    test:assertFalse(newLexerCustomAction(1, 4).'equals(newLexerCustomAction(2, 4)));
    test:assertTrue(LexerSkipActionINSTANCE.'equals(LexerSkipActionINSTANCE));
    test:assertFalse(LexerSkipActionINSTANCE.'equals(LexerMoreActionINSTANCE));
    test:assertFalse(LexerMoreActionINSTANCE.'equals(LexerPopModeActionINSTANCE));

    // K12: the indexed action's own equals
    LexerIndexedCustomAction i1 = newLexerIndexedCustomAction(6, newLexerCustomAction(1, 4));
    test:assertTrue(i1.'equals(newLexerIndexedCustomAction(6, newLexerCustomAction(1, 4))));
    test:assertFalse(i1.'equals(newLexerIndexedCustomAction(6, newLexerCustomAction(1, 5))));
    test:assertFalse(i1.'equals(newLexerIndexedCustomAction(7, newLexerCustomAction(1, 4))));
    test:assertFalse(i1.'equals(newLexerCustomAction(1, 4)));
}

@test:Config {}
function lexerActionsExecuteOnTheLexer() {
    var [lexer, _, _] = fakeLexer("ab");
    newLexerTypeAction(9).execute(lexer);
    test:assertEquals(lexer.getType(), 9);
    newLexerChannelAction(2).execute(lexer);
    test:assertEquals(lexer.channel, 2);
    newLexerModeAction(3).execute(lexer);
    test:assertEquals(lexer.mode, 3);
    newLexerPushModeAction(5).execute(lexer);
    test:assertEquals(lexer.mode, 5);
    LexerPopModeActionINSTANCE.execute(lexer);
    test:assertEquals(lexer.mode, 3);
    LexerSkipActionINSTANCE.execute(lexer);
    test:assertEquals(lexer.getType(), LexerSkip);
    LexerMoreActionINSTANCE.execute(lexer);
    test:assertEquals(lexer.getType(), LexerMore);
    newLexerIndexedCustomAction(0, newLexerTypeAction(4)).execute(lexer);
    test:assertEquals(lexer.getType(), 4);
    // the base lexer's action panics (K88)
    error? r = trap newLexerCustomAction(0, 0).execute(lexer);
    test:assertEquals((<error>r).message(), "action not implemented on Recognizer!");
    error? r2 = trap newBaseLexerAction(1).execute(lexer);
    test:assertEquals((<error>r2).message(), "Not implemented");
}
