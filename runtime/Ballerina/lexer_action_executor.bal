// Copyright (c) 2012-2022 The ANTLR Project. All rights reserved.
// Use of this file is governed by the BSD 3-clause license that
// can be found in the LICENSE.txt file in the project root.

// Represents an executor for a sequence of lexer actions which traversed during
// the Matching operation of a lexer rule (token).
//
// <p>The executor tracks position information for position-dependent lexer actions
// efficiently, ensuring that actions appearing only at the end of the rule do
// not cause bloating of the {@link DFA} created for the lexer.</p>

public class LexerActionExecutor {
    // No *Collectable: E40 (section 3.2, D152); a member by its methods alone.

    LexerAction[] lexerActions = [];
    int cachedHash = 0;

    // fixOffsetBeforeMatch creates a [LexerActionExecutor] which encodes the current offset
    // for position-dependent lexer actions.
    //
    // Normally, when the executor encounters lexer actions where
    // [LexerAction.isPositionDependent] returns true, it calls
    // [IntStream.Seek] on the input [CharStream] to set the input
    // position to the end of the current token. This behavior provides
    // for efficient [DFA] representation of lexer actions which appear at the end
    // of a lexer rule, even when the lexer rule Matches a variable number of
    // characters.
    //
    // Prior to traversing a Match transition in the [ATN], the current offset
    // from the token start index is assigned to all position-dependent lexer
    // actions which have not already been assigned a fixed offset. By storing
    // the offsets relative to the token start index, the [DFA] representation of
    // lexer actions which appear in the middle of tokens remains efficient due
    // to sharing among tokens of the same Length, regardless of their absolute
    // position in the input stream.
    //
    // If the current executor already has offsets assigned to all
    // position-dependent lexer actions, the method returns this instance.
    //
    // The offset is assigned to all position-dependent
    // lexer actions which do not already have offsets assigned.
    //
    // The func returns a [LexerActionExecutor] that stores input stream offsets
    // for all position-dependent lexer actions.
    function fixOffsetBeforeMatch(int offset) returns LexerActionExecutor {
        LexerAction[]? updatedLexerActions = ();
        foreach int i in 0 ..< self.lexerActions.length() {
            boolean ok = self.lexerActions[i] is LexerIndexedCustomAction;
            if self.lexerActions[i].getIsPositionDependent() && !ok {
                if updatedLexerActions is () {
                    // Go: make([]LexerAction, 0, len(l.lexerActions)), then append(..., l.lexerActions...)
                    LexerAction[] copied = [];
                    copied.push(...self.lexerActions);
                    updatedLexerActions = copied;
                }
                LexerAction[] updated = <LexerAction[]>updatedLexerActions;
                updated[i] = newLexerIndexedCustomAction(offset, self.lexerActions[i]);
            }
        }
        if updatedLexerActions is () {
            return self;
        }

        return newLexerActionExecutor(updatedLexerActions);
    }

    // Execute the actions encapsulated by l executor within the context of a
    // particular {@link Lexer}.
    //
    // <p>This method calls {@link IntStream//seek} to set the position of the
    // {@code input} {@link CharStream} prior to calling
    // {@link LexerAction//execute} on a position-dependent action. Before the
    // method returns, the input position will be restored to the same position
    // it was in when the method was invoked.</p>
    //
    // @param lexer The lexer instance.
    // @param input The input stream which is the source for the current token.
    // When l method is called, the current {@link IntStream//index} for
    // {@code input} should be the start of the following token, i.e. 1
    // character past the end of the current token.
    // @param startIndex The token start index. This value may be passed to
    // {@link IntStream//seek} to set the {@code input} position to the beginning
    // of the token.
    // /
    function execute(Lexer lexer, CharStream input, int startIndex) {
        boolean requiresSeek = false;
        int stopIndex = input.index();

        // Go: defer func() { if requiresSeek { input.Seek(stopIndex) } }(), run after the
        // loop below; the closure reads requiresSeek at exit time.

        foreach int i in 0 ..< self.lexerActions.length() {
            LexerAction lexerAction = self.lexerActions[i];
            if lexerAction is LexerIndexedCustomAction {
                LexerIndexedCustomAction la = lexerAction;
                int offset = la.offset;
                input.seek(startIndex + offset);
                lexerAction = <LexerAction>la.lexerAction;
                requiresSeek = (startIndex + offset) != stopIndex;
            } else if lexerAction.getIsPositionDependent() {
                input.seek(stopIndex);
                requiresSeek = false;
            }
            lexerAction.execute(lexer);
        }

        if requiresSeek {
            input.seek(stopIndex);
        }
    }

    public function hash() returns int {
        // Go: if l == nil { // TODO: Why is this here? l should not be nil
        //	return 61 }
        // A method has no nil receiver; callers test for nil (D101).

        // TODO: This is created from the action itself when the struct is created - will this be an issue at some point? Java uses the runtime assign hashcode
        return self.cachedHash;
    }

    public function 'equals(any other) returns boolean {
        if self === other {
            return true;
        }
        if other !is LexerActionExecutor {
            return false;
        }
        LexerActionExecutor othert = other;
        // Go: if othert == nil { return false } (a nil other fails the test above)
        if self.cachedHash != othert.cachedHash {
            return false;
        }
        if self.lexerActions.length() != othert.lexerActions.length() {
            return false;
        }
        // Go: slices.EqualFunc(l.lexerActions, othert.lexerActions, func(i, j LexerAction) bool { return i.Equals(j) })
        foreach int k in 0 ..< self.lexerActions.length() {
            if !self.lexerActions[k].'equals(othert.lexerActions[k]) {
                return false;
            }
        }
        return true;
    }
}

public function newLexerActionExecutor(LexerAction[]? lexerActions0) returns LexerActionExecutor {

    // Go: if lexerActions == nil { lexerActions = make([]LexerAction, 0) }
    LexerAction[] lexerActions = (lexerActions0 is ()) ? [] : lexerActions0;

    LexerActionExecutor l = new;

    l.lexerActions = lexerActions;

    // Caches the result of {@link //hashCode} since the hash code is an element
    // of the performance-critical {@link ATNConfig//hashCode} operation.
    l.cachedHash = murmurInit(0);
    foreach LexerAction a in lexerActions {
        l.cachedHash = murmurUpdate(l.cachedHash, a.hash());
    }
    l.cachedHash = murmurFinish(l.cachedHash, lexerActions.length());

    return l;
}

// LexerActionExecutorappend creates a [LexerActionExecutor] which executes the actions for
// the input [LexerActionExecutor] followed by a specified
// [LexerAction].
// TODO: This does not match the Java code
public function lexerActionExecutorappend(LexerActionExecutor? lexerActionExecutor, LexerAction lexerAction) returns LexerActionExecutor {
    if lexerActionExecutor is () {
        return newLexerActionExecutor([lexerAction]);
    }

    // K4: Java copies the actions; Go's append could write into the caller's backing array
    LexerAction[] lexerActions = lexerActionExecutor.lexerActions.slice(0);
    lexerActions.push(lexerAction);
    return newLexerActionExecutor(lexerActions);
}
