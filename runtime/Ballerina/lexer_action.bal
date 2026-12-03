// Copyright (c) 2012-2022 The ANTLR Project. All rights reserved.
// Use of this file is governed by the BSD 3-clause license that
// can be found in the LICENSE.txt file in the project root.

// LexerActionTypeChannel represents a [LexerChannelAction] action.
public const int LexerActionTypeChannel = 0;

// LexerActionTypeCustom represents a [LexerCustomAction] action.
public const int LexerActionTypeCustom = 1;

// LexerActionTypeMode represents a [LexerModeAction] action.
public const int LexerActionTypeMode = 2;

// LexerActionTypeMore represents a [LexerMoreAction] action.
public const int LexerActionTypeMore = 3;

// LexerActionTypePopMode represents a [LexerPopModeAction] action.
public const int LexerActionTypePopMode = 4;

// LexerActionTypePushMode represents a [LexerPushModeAction] action.
public const int LexerActionTypePushMode = 5;

// LexerActionTypeSkip represents a [LexerSkipAction] action.
public const int LexerActionTypeSkip = 6;

// LexerActionTypeType represents a [LexerTypeAction] action.
public const int LexerActionTypeType = 7;

public type LexerAction object {
    function getActionType() returns int;
    function getIsPositionDependent() returns boolean;
    function execute(Lexer lexer);
    public function hash() returns int;
    public function 'equals(LexerAction other) returns boolean;
};

public class BaseLexerAction {
    *LexerAction;

    int actionType = 0;
    boolean isPositionDependent = false;

    function execute(Lexer _p1) {
        panic error("Not implemented");
    }

    function getActionType() returns int {
        return self.actionType;
    }

    function getIsPositionDependent() returns boolean {
        return self.isPositionDependent;
    }

    public function hash() returns int {
        int h = murmurInit(0);
        h = murmurUpdate(h, self.actionType);
        return murmurFinish(h, 1);
    }

    public function 'equals(LexerAction other) returns boolean {
        return self.actionType == other.getActionType();
    }
}

public function newBaseLexerAction(int action) returns BaseLexerAction {
    BaseLexerAction la = new;

    la.actionType = action;
    la.isPositionDependent = false;

    return la;
}

// LexerSkipAction implements the [BaseLexerAction.Skip] lexer action by calling [Lexer.Skip].
//
// The Skip command does not have any parameters, so this action is
// implemented as a singleton instance exposed by the [LexerSkipActionINSTANCE].
public distinct class LexerSkipAction {
    *LexerAction;

    BaseLexerAction base = new;

    function getActionType() returns int => self.base.getActionType();
    function getIsPositionDependent() returns boolean => self.base.getIsPositionDependent();
    public function hash() returns int => self.base.hash();

    function execute(Lexer lexer) {
        lexer.skip();
    }

    // String returns a string representation of the current [LexerSkipAction].
    public function toString() returns string {
        return "skip";
    }

    public function 'equals(LexerAction other) returns boolean {
        return other.getActionType() == LexerActionTypeSkip;
    }
}

public function newLexerSkipAction() returns LexerSkipAction {
    LexerSkipAction la = new;
    la.base = newBaseLexerAction(LexerActionTypeSkip);
    return la;
}

// LexerSkipActionINSTANCE provides a singleton instance of this parameterless lexer action.
public LexerSkipAction LexerSkipActionINSTANCE = newLexerSkipAction();

//	Implements the {@code type} lexer action by calling {@link Lexer//setType}
//
// with the assigned type.
public distinct class LexerTypeAction {
    *LexerAction;

    BaseLexerAction base = new;

    int thetype = 0;

    function getActionType() returns int => self.base.getActionType();
    function getIsPositionDependent() returns boolean => self.base.getIsPositionDependent();

    function execute(Lexer lexer) {
        lexer.setType(self.thetype);
    }

    public function hash() returns int {
        int h = murmurInit(0);
        h = murmurUpdate(h, self.base.actionType);
        h = murmurUpdate(h, self.thetype);
        return murmurFinish(h, 2);
    }

    public function 'equals(LexerAction other) returns boolean {
        if self === other {
            return true;
        } else if other !is LexerTypeAction {
            return false;
        } else {
            return self.thetype == other.thetype;
        }
    }

    public function toString() returns string {
        // K25: Java's "type(N)"; Go printed "actionType(N)"
        return "type(" + self.thetype.toString() + ")";
    }
}

public function newLexerTypeAction(int thetype) returns LexerTypeAction {
    LexerTypeAction l = new;
    l.base = newBaseLexerAction(LexerActionTypeType);
    l.thetype = thetype;
    return l;
}

// LexerPushModeAction implements the pushMode lexer action by calling
// [Lexer.pushMode] with the assigned mode.
public distinct class LexerPushModeAction {
    *LexerAction;

    BaseLexerAction base = new;
    int mode = 0;

    function getActionType() returns int => self.base.getActionType();
    function getIsPositionDependent() returns boolean => self.base.getIsPositionDependent();

    // <p>This action is implemented by calling {@link Lexer//pushMode} with the
    // value provided by {@link //getMode}.</p>
    function execute(Lexer lexer) {
        lexer.pushMode(self.mode);
    }

    public function hash() returns int {
        int h = murmurInit(0);
        h = murmurUpdate(h, self.base.actionType);
        h = murmurUpdate(h, self.mode);
        return murmurFinish(h, 2);
    }

    public function 'equals(LexerAction other) returns boolean {
        if self === other {
            return true;
        } else if other !is LexerPushModeAction {
            return false;
        } else {
            return self.mode == other.mode;
        }
    }

    public function toString() returns string {
        return "pushMode(" + self.mode.toString() + ")";
    }
}

public function newLexerPushModeAction(int mode) returns LexerPushModeAction {

    LexerPushModeAction l = new;
    l.base = newBaseLexerAction(LexerActionTypePushMode);

    l.mode = mode;
    return l;
}

// LexerPopModeAction implements the popMode lexer action by calling [Lexer.popMode].
//
// The popMode command does not have any parameters, so this action is
// implemented as a singleton instance exposed by [LexerPopModeActionINSTANCE]
public distinct class LexerPopModeAction {
    *LexerAction;

    BaseLexerAction base = new;

    function getActionType() returns int => self.base.getActionType();
    function getIsPositionDependent() returns boolean => self.base.getIsPositionDependent();
    public function hash() returns int => self.base.hash();
    public function 'equals(LexerAction other) returns boolean => self.base.'equals(other);

    // <p>This action is implemented by calling {@link Lexer//popMode}.</p>
    function execute(Lexer lexer) {
        _ = lexer.popMode();
    }

    public function toString() returns string {
        return "popMode";
    }
}

public function newLexerPopModeAction() returns LexerPopModeAction {

    LexerPopModeAction l = new;

    l.base = newBaseLexerAction(LexerActionTypePopMode);

    return l;
}

public LexerPopModeAction LexerPopModeActionINSTANCE = newLexerPopModeAction();

// Implements the {@code more} lexer action by calling {@link Lexer//more}.
//
// <p>The {@code more} command does not have any parameters, so l action is
// implemented as a singleton instance exposed by {@link //INSTANCE}.</p>

public distinct class LexerMoreAction {
    *LexerAction;

    BaseLexerAction base = new;

    function getActionType() returns int => self.base.getActionType();
    function getIsPositionDependent() returns boolean => self.base.getIsPositionDependent();
    public function hash() returns int => self.base.hash();
    public function 'equals(LexerAction other) returns boolean => self.base.'equals(other);

    // <p>This action is implemented by calling {@link Lexer//popMode}.</p>
    function execute(Lexer lexer) {
        lexer.more();
    }

    public function toString() returns string {
        return "more";
    }
}

public function newLexerMoreAction() returns LexerMoreAction {
    LexerMoreAction l = new;
    l.base = newBaseLexerAction(LexerActionTypeMore);

    return l;
}

public LexerMoreAction LexerMoreActionINSTANCE = newLexerMoreAction();

// LexerModeAction implements the mode lexer action by calling [Lexer.mode] with
// the assigned mode.
public distinct class LexerModeAction {
    *LexerAction;

    BaseLexerAction base = new;
    int mode = 0;

    function getActionType() returns int => self.base.getActionType();
    function getIsPositionDependent() returns boolean => self.base.getIsPositionDependent();

    // <p>This action is implemented by calling {@link Lexer//mode} with the
    // value provided by {@link //getMode}.</p>
    function execute(Lexer lexer) {
        lexer.setMode(self.mode);
    }

    public function hash() returns int {
        int h = murmurInit(0);
        h = murmurUpdate(h, self.base.actionType);
        h = murmurUpdate(h, self.mode);
        return murmurFinish(h, 2);
    }

    public function 'equals(LexerAction other) returns boolean {
        if self === other {
            return true;
        } else if other !is LexerModeAction {
            return false;
        } else {
            return self.mode == other.mode;
        }
    }

    public function toString() returns string {
        return "mode(" + self.mode.toString() + ")";
    }
}

public function newLexerModeAction(int mode) returns LexerModeAction {
    LexerModeAction l = new;
    l.base = newBaseLexerAction(LexerActionTypeMode);
    l.mode = mode;
    return l;
}

// Executes a custom lexer action by calling {@link Recognizer//action} with the
// rule and action indexes assigned to the custom action. The implementation of
// a custom action is added to the generated code for the lexer in an override
// of {@link Recognizer//action} when the grammar is compiled.
//
// <p>This class may represent embedded actions created with the <code>{...}</code>
// syntax in ANTLR 4, as well as actions created for lexer commands where the
// command argument could not be evaluated when the grammar was compiled.</p>

// Constructs a custom lexer action with the specified rule and action
// indexes.
//
// @param ruleIndex The rule index to use for calls to
// {@link Recognizer//action}.
// @param actionIndex The action index to use for calls to
// {@link Recognizer//action}.

public distinct class LexerCustomAction {
    *LexerAction;

    BaseLexerAction base = new;
    int ruleIndex = 0;
    int actionIndex = 0;

    function getActionType() returns int => self.base.getActionType();
    function getIsPositionDependent() returns boolean => self.base.getIsPositionDependent();

    // <p>Custom actions are implemented by calling {@link Lexer//action} with the
    // appropriate rule and action indexes.</p>
    function execute(Lexer lexer) {
        lexer.action((), self.ruleIndex, self.actionIndex);
    }

    public function hash() returns int {
        int h = murmurInit(0);
        h = murmurUpdate(h, self.base.actionType);
        h = murmurUpdate(h, self.ruleIndex);
        h = murmurUpdate(h, self.actionIndex);
        return murmurFinish(h, 3);
    }

    public function 'equals(LexerAction other) returns boolean {
        if self === other {
            return true;
        } else if other !is LexerCustomAction {
            return false;
        } else {
            return self.ruleIndex == other.ruleIndex &&
                self.actionIndex == other.actionIndex;
        }
    }
}

public function newLexerCustomAction(int ruleIndex, int actionIndex) returns LexerCustomAction {
    LexerCustomAction l = new;
    l.base = newBaseLexerAction(LexerActionTypeCustom);
    l.ruleIndex = ruleIndex;
    l.actionIndex = actionIndex;
    l.base.isPositionDependent = true;
    return l;
}

// LexerChannelAction implements the channel lexer action by calling
// [Lexer.setChannel] with the assigned channel.
//
// Constructs a new channel action with the specified channel value.
public distinct class LexerChannelAction {
    *LexerAction;

    BaseLexerAction base = new;
    int channel = 0;

    function getActionType() returns int => self.base.getActionType();
    function getIsPositionDependent() returns boolean => self.base.getIsPositionDependent();

    // <p>This action is implemented by calling {@link Lexer//setChannel} with the
    // value provided by {@link //getChannel}.</p>
    function execute(Lexer lexer) {
        lexer.setChannel(self.channel);
    }

    public function hash() returns int {
        int h = murmurInit(0);
        h = murmurUpdate(h, self.base.actionType);
        h = murmurUpdate(h, self.channel);
        return murmurFinish(h, 2);
    }

    public function 'equals(LexerAction other) returns boolean {
        if self === other {
            return true;
        } else if other !is LexerChannelAction {
            return false;
        } else {
            return self.channel == other.channel;
        }
    }

    public function toString() returns string {
        return "channel(" + self.channel.toString() + ")";
    }
}

// NewLexerChannelAction creates a channel lexer action by calling
// [Lexer.setChannel] with the assigned channel.
//
// Constructs a new channel action with the specified channel value.
public function newLexerChannelAction(int channel) returns LexerChannelAction {
    LexerChannelAction l = new;
    l.base = newBaseLexerAction(LexerActionTypeChannel);
    l.channel = channel;
    return l;
}

// This implementation of {@link LexerAction} is used for tracking input offsets
// for position-dependent actions within a {@link LexerActionExecutor}.
//
// <p>This action is not serialized as part of the ATN, and is only required for
// position-dependent lexer actions which appear at a location other than the
// end of a rule. For more information about DFA optimizations employed for
// lexer actions, see {@link LexerActionExecutor//append} and
// {@link LexerActionExecutor//fixOffsetBeforeMatch}.</p>

public distinct class LexerIndexedCustomAction {
    *LexerAction;

    BaseLexerAction base = new;
    int offset = 0;
    LexerAction? lexerAction = ();
    // K13: Go's own isPositionDependent field, which hid the base's, is left out

    function getActionType() returns int => self.base.getActionType();
    function getIsPositionDependent() returns boolean => self.base.getIsPositionDependent();

    // <p>This method calls {@link //execute} on the result of {@link //getAction}
    // using the provided {@code lexer}.</p>
    function execute(Lexer lexer) {
        // assume the input stream position was properly set by the calling code
        (<LexerAction>self.lexerAction).execute(lexer);
    }

    public function hash() returns int {
        int h = murmurInit(0);
        h = murmurUpdate(h, self.offset);
        h = murmurUpdate(h, (<LexerAction>self.lexerAction).hash());
        return murmurFinish(h, 2);
    }

    // K12: Go's lower-case equals didn't override Equals
    public function 'equals(LexerAction other) returns boolean {
        if self === other {
            return true;
        } else if other !is LexerIndexedCustomAction {
            return false;
        } else {
            return self.offset == other.offset &&
                (<LexerAction>self.lexerAction).'equals(<LexerAction>other.lexerAction);
        }
    }
}

// NewLexerIndexedCustomAction constructs a new indexed custom action by associating a character offset
// with a [LexerAction].
//
// Note: This class is only required for lexer actions for which
// [LexerAction.isPositionDependent] returns true.
//
// The offset points into the input [CharStream], relative to
// the token start index, at which the specified lexerAction should be
// executed.
public function newLexerIndexedCustomAction(int offset, LexerAction lexerAction) returns LexerIndexedCustomAction {

    LexerIndexedCustomAction l = new;
    l.base = newBaseLexerAction(lexerAction.getActionType());

    l.offset = offset;
    l.lexerAction = lexerAction;
    // K13: Java's isPositionDependent() is true; Go set its own field, which
    // getIsPositionDependent didn't read
    l.base.isPositionDependent = true;

    return l;
}
