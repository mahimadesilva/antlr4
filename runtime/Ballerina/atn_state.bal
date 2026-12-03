// Copyright (c) 2012-2022 The ANTLR Project. All rights reserved.
// Use of this file is governed by the BSD 3-clause license that
// can be found in the LICENSE.txt file in the project root.

import ballerina/io;

// Constants for serialization.
public const int ATNStateInvalidType = 0;
public const int ATNStateBasic = 1;
public const int ATNStateRuleStart = 2;
public const int ATNStateBlockStart = 3;
public const int ATNStatePlusBlockStart = 4;
public const int ATNStateStarBlockStart = 5;
public const int ATNStateTokenStart = 6;
public const int ATNStateRuleStop = 7;
public const int ATNStateBlockEnd = 8;
public const int ATNStateStarLoopBack = 9;
public const int ATNStateStarLoopEntry = 10;
public const int ATNStatePlusLoopBack = 11;
public const int ATNStateLoopEnd = 12;

public const int ATNStateInvalidStateNumber = -1;

//goland:noinspection GoUnusedGlobalVariable
public int ATNStateInitialNumTransitions = 4;

public type ATNState object {
    public function getEpsilonOnlyTransitions() returns boolean;

    public function getRuleIndex() returns int;
    public function setRuleIndex(int v);

    public function getNextTokenWithinRule() returns IntervalSet?;
    public function setNextTokenWithinRule(IntervalSet? v);

    public function getATN() returns ATN?;
    public function setATN(ATN? atn);

    public function getStateType() returns int;

    public function getStateNumber() returns int;
    public function setStateNumber(int stateNumber);

    public function getTransitions() returns Transition[];
    public function setTransitions(Transition[] t);
    public function addTransition(Transition trans, int index);

    public function toString() returns string;
    public function hash() returns int;
    public function 'equals(Collectable? other) returns boolean;
};

public class BaseATNState {
    *ATNState;

    // NextTokenWithinRule caches lookahead during parsing. Not used during construction.
    public IntervalSet? nextTokenWithinRule = ();

    // atn is the current ATN.
    ATN? atn = ();

    boolean epsilonOnlyTransitions = false;

    // ruleIndex tracks the Rule index because there are no Rule objects at runtime.
    int ruleIndex = 0;

    int stateNumber = 0;

    int stateType = 0;

    // Track the transitions emanating from this ATN state.
    Transition[] transitions = [];

    public function getRuleIndex() returns int {
        return self.ruleIndex;
    }

    public function setRuleIndex(int v) {
        self.ruleIndex = v;
    }
    public function getEpsilonOnlyTransitions() returns boolean {
        return self.epsilonOnlyTransitions;
    }

    public function getATN() returns ATN? {
        return self.atn;
    }

    public function setATN(ATN? atn) {
        self.atn = atn;
    }

    public function getTransitions() returns Transition[] {
        return self.transitions;
    }

    public function setTransitions(Transition[] t) {
        self.transitions = t;
    }

    public function getStateType() returns int {
        return self.stateType;
    }

    public function getStateNumber() returns int {
        return self.stateNumber;
    }

    public function setStateNumber(int stateNumber) {
        self.stateNumber = stateNumber;
    }

    public function getNextTokenWithinRule() returns IntervalSet? {
        return self.nextTokenWithinRule;
    }

    public function setNextTokenWithinRule(IntervalSet? v) {
        self.nextTokenWithinRule = v;
    }

    public function hash() returns int {
        return self.stateNumber;
    }

    public function toString() returns string {
        return self.stateNumber.toString();
    }

    public function 'equals(Collectable? other) returns boolean {
        if other is ATNState {
            return self.stateNumber == other.getStateNumber();
        }

        return false;
    }

    function isNonGreedyExitState() returns boolean {
        return false;
    }

    public function addTransition(Transition trans, int index) {
        if self.transitions.length() == 0 {
            self.epsilonOnlyTransitions = trans.getIsEpsilon();
        } else if self.epsilonOnlyTransitions != trans.getIsEpsilon() {
            io:fprint(io:stderr, "ATN state " + self.stateNumber.toString() + " has both epsilon and non-epsilon transitions.\n");
            self.epsilonOnlyTransitions = false;
        }

        // Java's check for a transition that is already present (K7).
        boolean alreadyPresent = false;
        foreach Transition t in self.transitions {
            if (<ATNState>t.getTarget()).getStateNumber() == (<ATNState>trans.getTarget()).getStateNumber() {
                IntervalSet? tLabel = t.getLabel();
                IntervalSet? eLabel = trans.getLabel();
                if tLabel !is () && eLabel !is () && tLabel.'equals(eLabel) {
                    alreadyPresent = true;
                    break;
                } else if t.getIsEpsilon() && trans.getIsEpsilon() {
                    alreadyPresent = true;
                    break;
                }
            }
        }
        if !alreadyPresent {
            if index == -1 {
                self.transitions.push(trans);
            } else {
                self.transitions = [...self.transitions.slice(0, index), trans, ...self.transitions.slice(index)];
                // TODO: as.transitions.splice(index, 1, trans)
            }
        }
    }
}

public function newATNState() returns BaseATNState {
    BaseATNState s = new;
    s.stateNumber = ATNStateInvalidStateNumber;
    s.stateType = ATNStateInvalidType;
    return s;
}

public distinct class BasicState {
    *ATNState;

    BaseATNState base = new;

    public function getEpsilonOnlyTransitions() returns boolean => self.base.getEpsilonOnlyTransitions();
    public function getRuleIndex() returns int => self.base.getRuleIndex();
    public function setRuleIndex(int v) => self.base.setRuleIndex(v);
    public function getATN() returns ATN? => self.base.getATN();
    public function setATN(ATN? atn) => self.base.setATN(atn);
    public function getTransitions() returns Transition[] => self.base.getTransitions();
    public function setTransitions(Transition[] t) => self.base.setTransitions(t);
    public function getStateType() returns int => self.base.getStateType();
    public function getStateNumber() returns int => self.base.getStateNumber();
    public function setStateNumber(int stateNumber) => self.base.setStateNumber(stateNumber);
    public function getNextTokenWithinRule() returns IntervalSet? => self.base.getNextTokenWithinRule();
    public function setNextTokenWithinRule(IntervalSet? v) => self.base.setNextTokenWithinRule(v);
    public function hash() returns int => self.base.hash();
    public function toString() returns string => self.base.toString();
    public function 'equals(Collectable? other) returns boolean => self.base.'equals(other);
    function isNonGreedyExitState() returns boolean => self.base.isNonGreedyExitState();
    public function addTransition(Transition trans, int index) => self.base.addTransition(trans, index);
}

public function newBasicState() returns BasicState {
    BaseATNState a = new;
    a.stateNumber = ATNStateInvalidStateNumber;
    a.stateType = ATNStateBasic;
    BasicState s = new;
    s.base = a;
    return s;
}

public type DecisionState object {
    *ATNState;

    function getDecision() returns int;
    function setDecision(int b);

    function getNonGreedy() returns boolean;
    function setNonGreedy(boolean b);
};

public class BaseDecisionState {
    *DecisionState;

    BaseATNState base = new;
    int decision = 0;
    boolean nonGreedy = false;

    public function getEpsilonOnlyTransitions() returns boolean => self.base.getEpsilonOnlyTransitions();
    public function getRuleIndex() returns int => self.base.getRuleIndex();
    public function setRuleIndex(int v) => self.base.setRuleIndex(v);
    public function getATN() returns ATN? => self.base.getATN();
    public function setATN(ATN? atn) => self.base.setATN(atn);
    public function getTransitions() returns Transition[] => self.base.getTransitions();
    public function setTransitions(Transition[] t) => self.base.setTransitions(t);
    public function getStateType() returns int => self.base.getStateType();
    public function getStateNumber() returns int => self.base.getStateNumber();
    public function setStateNumber(int stateNumber) => self.base.setStateNumber(stateNumber);
    public function getNextTokenWithinRule() returns IntervalSet? => self.base.getNextTokenWithinRule();
    public function setNextTokenWithinRule(IntervalSet? v) => self.base.setNextTokenWithinRule(v);
    public function hash() returns int => self.base.hash();
    public function toString() returns string => self.base.toString();
    public function 'equals(Collectable? other) returns boolean => self.base.'equals(other);
    function isNonGreedyExitState() returns boolean => self.base.isNonGreedyExitState();
    public function addTransition(Transition trans, int index) => self.base.addTransition(trans, index);

    function getDecision() returns int {
        return self.decision;
    }

    function setDecision(int b) {
        self.decision = b;
    }

    function getNonGreedy() returns boolean {
        return self.nonGreedy;
    }

    function setNonGreedy(boolean b) {
        self.nonGreedy = b;
    }
}

public function newBaseDecisionState() returns BaseDecisionState {
    BaseATNState a = new;
    a.stateNumber = ATNStateInvalidStateNumber;
    a.stateType = ATNStateBasic;
    BaseDecisionState s = new;
    s.base = a;
    s.decision = -1;
    return s;
}

public type BlockStartState object {
    *DecisionState;

    function getEndState() returns ATNState?;
    function setEndState(ATNState? b);
};

// BaseBlockStartState is the start of a regular (...) block.
public class BaseBlockStartState {
    *BlockStartState;

    BaseDecisionState base = new;
    BlockEndState? endState = ();

    public function getEpsilonOnlyTransitions() returns boolean => self.base.getEpsilonOnlyTransitions();
    public function getRuleIndex() returns int => self.base.getRuleIndex();
    public function setRuleIndex(int v) => self.base.setRuleIndex(v);
    public function getATN() returns ATN? => self.base.getATN();
    public function setATN(ATN? atn) => self.base.setATN(atn);
    public function getTransitions() returns Transition[] => self.base.getTransitions();
    public function setTransitions(Transition[] t) => self.base.setTransitions(t);
    public function getStateType() returns int => self.base.getStateType();
    public function getStateNumber() returns int => self.base.getStateNumber();
    public function setStateNumber(int stateNumber) => self.base.setStateNumber(stateNumber);
    public function getNextTokenWithinRule() returns IntervalSet? => self.base.getNextTokenWithinRule();
    public function setNextTokenWithinRule(IntervalSet? v) => self.base.setNextTokenWithinRule(v);
    public function hash() returns int => self.base.hash();
    public function toString() returns string => self.base.toString();
    public function 'equals(Collectable? other) returns boolean => self.base.'equals(other);
    function isNonGreedyExitState() returns boolean => self.base.isNonGreedyExitState();
    public function addTransition(Transition trans, int index) => self.base.addTransition(trans, index);
    function getDecision() returns int => self.base.getDecision();
    function setDecision(int b) => self.base.setDecision(b);
    function getNonGreedy() returns boolean => self.base.getNonGreedy();
    function setNonGreedy(boolean b) => self.base.setNonGreedy(b);

    function getEndState() returns ATNState? {
        return self.endState;
    }

    function setEndState(ATNState? b) {
        self.endState = <BlockEndState?>b;
    }
}

public function newBlockStartState() returns BaseBlockStartState {
    BaseATNState a = new;
    a.stateNumber = ATNStateInvalidStateNumber;
    a.stateType = ATNStateBasic;
    BaseDecisionState d = new;
    d.base = a;
    d.decision = -1;
    BaseBlockStartState s = new;
    s.base = d;
    return s;
}

public distinct class BasicBlockStartState {
    *BlockStartState;
    // var _ BlockStartState = &BasicBlockStartState{}

    BaseBlockStartState base = new;

    public function getEpsilonOnlyTransitions() returns boolean => self.base.getEpsilonOnlyTransitions();
    public function getRuleIndex() returns int => self.base.getRuleIndex();
    public function setRuleIndex(int v) => self.base.setRuleIndex(v);
    public function getATN() returns ATN? => self.base.getATN();
    public function setATN(ATN? atn) => self.base.setATN(atn);
    public function getTransitions() returns Transition[] => self.base.getTransitions();
    public function setTransitions(Transition[] t) => self.base.setTransitions(t);
    public function getStateType() returns int => self.base.getStateType();
    public function getStateNumber() returns int => self.base.getStateNumber();
    public function setStateNumber(int stateNumber) => self.base.setStateNumber(stateNumber);
    public function getNextTokenWithinRule() returns IntervalSet? => self.base.getNextTokenWithinRule();
    public function setNextTokenWithinRule(IntervalSet? v) => self.base.setNextTokenWithinRule(v);
    public function hash() returns int => self.base.hash();
    public function toString() returns string => self.base.toString();
    public function 'equals(Collectable? other) returns boolean => self.base.'equals(other);
    function isNonGreedyExitState() returns boolean => self.base.isNonGreedyExitState();
    public function addTransition(Transition trans, int index) => self.base.addTransition(trans, index);
    function getDecision() returns int => self.base.getDecision();
    function setDecision(int b) => self.base.setDecision(b);
    function getNonGreedy() returns boolean => self.base.getNonGreedy();
    function setNonGreedy(boolean b) => self.base.setNonGreedy(b);
    function getEndState() returns ATNState? => self.base.getEndState();
    function setEndState(ATNState? b) => self.base.setEndState(b);
}

public function newBasicBlockStartState() returns BasicBlockStartState {
    BaseATNState a = new;
    a.stateNumber = ATNStateInvalidStateNumber;
    a.stateType = ATNStateBlockStart;
    BaseDecisionState d = new;
    d.base = a;
    d.decision = -1; // K51
    BaseBlockStartState b = new;
    b.base = d;
    BasicBlockStartState s = new;
    s.base = b;
    return s;
}

// BlockEndState is a terminal node of a simple (a|b|c) block.
public distinct class BlockEndState {
    *ATNState;

    BaseATNState base = new;
    ATNState? startState = ();

    public function getEpsilonOnlyTransitions() returns boolean => self.base.getEpsilonOnlyTransitions();
    public function getRuleIndex() returns int => self.base.getRuleIndex();
    public function setRuleIndex(int v) => self.base.setRuleIndex(v);
    public function getATN() returns ATN? => self.base.getATN();
    public function setATN(ATN? atn) => self.base.setATN(atn);
    public function getTransitions() returns Transition[] => self.base.getTransitions();
    public function setTransitions(Transition[] t) => self.base.setTransitions(t);
    public function getStateType() returns int => self.base.getStateType();
    public function getStateNumber() returns int => self.base.getStateNumber();
    public function setStateNumber(int stateNumber) => self.base.setStateNumber(stateNumber);
    public function getNextTokenWithinRule() returns IntervalSet? => self.base.getNextTokenWithinRule();
    public function setNextTokenWithinRule(IntervalSet? v) => self.base.setNextTokenWithinRule(v);
    public function hash() returns int => self.base.hash();
    public function toString() returns string => self.base.toString();
    public function 'equals(Collectable? other) returns boolean => self.base.'equals(other);
    function isNonGreedyExitState() returns boolean => self.base.isNonGreedyExitState();
    public function addTransition(Transition trans, int index) => self.base.addTransition(trans, index);
}

public function newBlockEndState() returns BlockEndState {
    BaseATNState a = new;
    a.stateNumber = ATNStateInvalidStateNumber;
    a.stateType = ATNStateBlockEnd;
    BlockEndState s = new;
    s.base = a;
    s.startState = ();
    return s;
}

// RuleStopState is the last node in the ATN for a rule, unless that rule is the
// start symbol. In that case, there is one transition to EOF. Later, we might
// encode references to all calls to this rule to compute FOLLOW sets for error
// handling.
public distinct class RuleStopState {
    *ATNState;

    BaseATNState base = new;

    public function getEpsilonOnlyTransitions() returns boolean => self.base.getEpsilonOnlyTransitions();
    public function getRuleIndex() returns int => self.base.getRuleIndex();
    public function setRuleIndex(int v) => self.base.setRuleIndex(v);
    public function getATN() returns ATN? => self.base.getATN();
    public function setATN(ATN? atn) => self.base.setATN(atn);
    public function getTransitions() returns Transition[] => self.base.getTransitions();
    public function setTransitions(Transition[] t) => self.base.setTransitions(t);
    public function getStateType() returns int => self.base.getStateType();
    public function getStateNumber() returns int => self.base.getStateNumber();
    public function setStateNumber(int stateNumber) => self.base.setStateNumber(stateNumber);
    public function getNextTokenWithinRule() returns IntervalSet? => self.base.getNextTokenWithinRule();
    public function setNextTokenWithinRule(IntervalSet? v) => self.base.setNextTokenWithinRule(v);
    public function hash() returns int => self.base.hash();
    public function toString() returns string => self.base.toString();
    public function 'equals(Collectable? other) returns boolean => self.base.'equals(other);
    function isNonGreedyExitState() returns boolean => self.base.isNonGreedyExitState();
    public function addTransition(Transition trans, int index) => self.base.addTransition(trans, index);
}

public function newRuleStopState() returns RuleStopState {
    BaseATNState a = new;
    a.stateNumber = ATNStateInvalidStateNumber;
    a.stateType = ATNStateRuleStop;
    RuleStopState s = new;
    s.base = a;
    return s;
}

public distinct class RuleStartState {
    *ATNState;

    BaseATNState base = new;
    ATNState? stopState = ();
    boolean isPrecedenceRule = false;

    public function getEpsilonOnlyTransitions() returns boolean => self.base.getEpsilonOnlyTransitions();
    public function getRuleIndex() returns int => self.base.getRuleIndex();
    public function setRuleIndex(int v) => self.base.setRuleIndex(v);
    public function getATN() returns ATN? => self.base.getATN();
    public function setATN(ATN? atn) => self.base.setATN(atn);
    public function getTransitions() returns Transition[] => self.base.getTransitions();
    public function setTransitions(Transition[] t) => self.base.setTransitions(t);
    public function getStateType() returns int => self.base.getStateType();
    public function getStateNumber() returns int => self.base.getStateNumber();
    public function setStateNumber(int stateNumber) => self.base.setStateNumber(stateNumber);
    public function getNextTokenWithinRule() returns IntervalSet? => self.base.getNextTokenWithinRule();
    public function setNextTokenWithinRule(IntervalSet? v) => self.base.setNextTokenWithinRule(v);
    public function hash() returns int => self.base.hash();
    public function toString() returns string => self.base.toString();
    public function 'equals(Collectable? other) returns boolean => self.base.'equals(other);
    function isNonGreedyExitState() returns boolean => self.base.isNonGreedyExitState();
    public function addTransition(Transition trans, int index) => self.base.addTransition(trans, index);
}

public function newRuleStartState() returns RuleStartState {
    BaseATNState a = new;
    a.stateNumber = ATNStateInvalidStateNumber;
    a.stateType = ATNStateRuleStart;
    RuleStartState s = new;
    s.base = a;
    return s;
}

// PlusLoopbackState is a decision state for A+ and (A|B)+. It has two
// transitions: one to the loop back to start of the block, and one to exit.
public distinct class PlusLoopbackState {
    *DecisionState;

    BaseDecisionState base = new;

    public function getEpsilonOnlyTransitions() returns boolean => self.base.getEpsilonOnlyTransitions();
    public function getRuleIndex() returns int => self.base.getRuleIndex();
    public function setRuleIndex(int v) => self.base.setRuleIndex(v);
    public function getATN() returns ATN? => self.base.getATN();
    public function setATN(ATN? atn) => self.base.setATN(atn);
    public function getTransitions() returns Transition[] => self.base.getTransitions();
    public function setTransitions(Transition[] t) => self.base.setTransitions(t);
    public function getStateType() returns int => self.base.getStateType();
    public function getStateNumber() returns int => self.base.getStateNumber();
    public function setStateNumber(int stateNumber) => self.base.setStateNumber(stateNumber);
    public function getNextTokenWithinRule() returns IntervalSet? => self.base.getNextTokenWithinRule();
    public function setNextTokenWithinRule(IntervalSet? v) => self.base.setNextTokenWithinRule(v);
    public function hash() returns int => self.base.hash();
    public function toString() returns string => self.base.toString();
    public function 'equals(Collectable? other) returns boolean => self.base.'equals(other);
    function isNonGreedyExitState() returns boolean => self.base.isNonGreedyExitState();
    public function addTransition(Transition trans, int index) => self.base.addTransition(trans, index);
    function getDecision() returns int => self.base.getDecision();
    function setDecision(int b) => self.base.setDecision(b);
    function getNonGreedy() returns boolean => self.base.getNonGreedy();
    function setNonGreedy(boolean b) => self.base.setNonGreedy(b);
}

public function newPlusLoopbackState() returns PlusLoopbackState {
    BaseATNState a = new;
    a.stateNumber = ATNStateInvalidStateNumber;
    a.stateType = ATNStatePlusLoopBack;
    BaseDecisionState d = new;
    d.base = a;
    d.decision = -1; // K51
    PlusLoopbackState s = new;
    s.base = d;
    return s;
}

// PlusBlockStartState is the start of a (A|B|...)+ loop. Technically it is a
// decision state; we don't use it for code generation. Somebody might need it,
// it is included for completeness. In reality, PlusLoopbackState is the real
// decision-making node for A+.
public distinct class PlusBlockStartState {
    *BlockStartState;
    // var _ BlockStartState = &PlusBlockStartState{}

    BaseBlockStartState base = new;
    ATNState? loopBackState = ();

    public function getEpsilonOnlyTransitions() returns boolean => self.base.getEpsilonOnlyTransitions();
    public function getRuleIndex() returns int => self.base.getRuleIndex();
    public function setRuleIndex(int v) => self.base.setRuleIndex(v);
    public function getATN() returns ATN? => self.base.getATN();
    public function setATN(ATN? atn) => self.base.setATN(atn);
    public function getTransitions() returns Transition[] => self.base.getTransitions();
    public function setTransitions(Transition[] t) => self.base.setTransitions(t);
    public function getStateType() returns int => self.base.getStateType();
    public function getStateNumber() returns int => self.base.getStateNumber();
    public function setStateNumber(int stateNumber) => self.base.setStateNumber(stateNumber);
    public function getNextTokenWithinRule() returns IntervalSet? => self.base.getNextTokenWithinRule();
    public function setNextTokenWithinRule(IntervalSet? v) => self.base.setNextTokenWithinRule(v);
    public function hash() returns int => self.base.hash();
    public function toString() returns string => self.base.toString();
    public function 'equals(Collectable? other) returns boolean => self.base.'equals(other);
    function isNonGreedyExitState() returns boolean => self.base.isNonGreedyExitState();
    public function addTransition(Transition trans, int index) => self.base.addTransition(trans, index);
    function getDecision() returns int => self.base.getDecision();
    function setDecision(int b) => self.base.setDecision(b);
    function getNonGreedy() returns boolean => self.base.getNonGreedy();
    function setNonGreedy(boolean b) => self.base.setNonGreedy(b);
    function getEndState() returns ATNState? => self.base.getEndState();
    function setEndState(ATNState? b) => self.base.setEndState(b);
}

public function newPlusBlockStartState() returns PlusBlockStartState {
    BaseATNState a = new;
    a.stateNumber = ATNStateInvalidStateNumber;
    a.stateType = ATNStatePlusBlockStart;
    BaseDecisionState d = new;
    d.base = a;
    d.decision = -1; // K51
    BaseBlockStartState b = new;
    b.base = d;
    PlusBlockStartState s = new;
    s.base = b;
    return s;
}

// StarBlockStartState is the block that begins a closure loop.
public distinct class StarBlockStartState {
    *BlockStartState;
    // var _ BlockStartState = &StarBlockStartState{}

    BaseBlockStartState base = new;

    public function getEpsilonOnlyTransitions() returns boolean => self.base.getEpsilonOnlyTransitions();
    public function getRuleIndex() returns int => self.base.getRuleIndex();
    public function setRuleIndex(int v) => self.base.setRuleIndex(v);
    public function getATN() returns ATN? => self.base.getATN();
    public function setATN(ATN? atn) => self.base.setATN(atn);
    public function getTransitions() returns Transition[] => self.base.getTransitions();
    public function setTransitions(Transition[] t) => self.base.setTransitions(t);
    public function getStateType() returns int => self.base.getStateType();
    public function getStateNumber() returns int => self.base.getStateNumber();
    public function setStateNumber(int stateNumber) => self.base.setStateNumber(stateNumber);
    public function getNextTokenWithinRule() returns IntervalSet? => self.base.getNextTokenWithinRule();
    public function setNextTokenWithinRule(IntervalSet? v) => self.base.setNextTokenWithinRule(v);
    public function hash() returns int => self.base.hash();
    public function toString() returns string => self.base.toString();
    public function 'equals(Collectable? other) returns boolean => self.base.'equals(other);
    function isNonGreedyExitState() returns boolean => self.base.isNonGreedyExitState();
    public function addTransition(Transition trans, int index) => self.base.addTransition(trans, index);
    function getDecision() returns int => self.base.getDecision();
    function setDecision(int b) => self.base.setDecision(b);
    function getNonGreedy() returns boolean => self.base.getNonGreedy();
    function setNonGreedy(boolean b) => self.base.setNonGreedy(b);
    function getEndState() returns ATNState? => self.base.getEndState();
    function setEndState(ATNState? b) => self.base.setEndState(b);
}

public function newStarBlockStartState() returns StarBlockStartState {
    BaseATNState a = new;
    a.stateNumber = ATNStateInvalidStateNumber;
    a.stateType = ATNStateStarBlockStart;
    BaseDecisionState d = new;
    d.base = a;
    d.decision = -1; // K51
    BaseBlockStartState b = new;
    b.base = d;
    StarBlockStartState s = new;
    s.base = b;
    return s;
}

public distinct class StarLoopbackState {
    *ATNState;

    BaseATNState base = new;

    public function getEpsilonOnlyTransitions() returns boolean => self.base.getEpsilonOnlyTransitions();
    public function getRuleIndex() returns int => self.base.getRuleIndex();
    public function setRuleIndex(int v) => self.base.setRuleIndex(v);
    public function getATN() returns ATN? => self.base.getATN();
    public function setATN(ATN? atn) => self.base.setATN(atn);
    public function getTransitions() returns Transition[] => self.base.getTransitions();
    public function setTransitions(Transition[] t) => self.base.setTransitions(t);
    public function getStateType() returns int => self.base.getStateType();
    public function getStateNumber() returns int => self.base.getStateNumber();
    public function setStateNumber(int stateNumber) => self.base.setStateNumber(stateNumber);
    public function getNextTokenWithinRule() returns IntervalSet? => self.base.getNextTokenWithinRule();
    public function setNextTokenWithinRule(IntervalSet? v) => self.base.setNextTokenWithinRule(v);
    public function hash() returns int => self.base.hash();
    public function toString() returns string => self.base.toString();
    public function 'equals(Collectable? other) returns boolean => self.base.'equals(other);
    function isNonGreedyExitState() returns boolean => self.base.isNonGreedyExitState();
    public function addTransition(Transition trans, int index) => self.base.addTransition(trans, index);
}

public function newStarLoopbackState() returns StarLoopbackState {
    BaseATNState a = new;
    a.stateNumber = ATNStateInvalidStateNumber;
    a.stateType = ATNStateStarLoopBack;
    StarLoopbackState s = new;
    s.base = a;
    return s;
}

public distinct class StarLoopEntryState {
    *DecisionState;

    BaseDecisionState base = new;
    ATNState? loopBackState = ();
    boolean precedenceRuleDecision = false;

    public function getEpsilonOnlyTransitions() returns boolean => self.base.getEpsilonOnlyTransitions();
    public function getRuleIndex() returns int => self.base.getRuleIndex();
    public function setRuleIndex(int v) => self.base.setRuleIndex(v);
    public function getATN() returns ATN? => self.base.getATN();
    public function setATN(ATN? atn) => self.base.setATN(atn);
    public function getTransitions() returns Transition[] => self.base.getTransitions();
    public function setTransitions(Transition[] t) => self.base.setTransitions(t);
    public function getStateType() returns int => self.base.getStateType();
    public function getStateNumber() returns int => self.base.getStateNumber();
    public function setStateNumber(int stateNumber) => self.base.setStateNumber(stateNumber);
    public function getNextTokenWithinRule() returns IntervalSet? => self.base.getNextTokenWithinRule();
    public function setNextTokenWithinRule(IntervalSet? v) => self.base.setNextTokenWithinRule(v);
    public function hash() returns int => self.base.hash();
    public function toString() returns string => self.base.toString();
    public function 'equals(Collectable? other) returns boolean => self.base.'equals(other);
    function isNonGreedyExitState() returns boolean => self.base.isNonGreedyExitState();
    public function addTransition(Transition trans, int index) => self.base.addTransition(trans, index);
    function getDecision() returns int => self.base.getDecision();
    function setDecision(int b) => self.base.setDecision(b);
    function getNonGreedy() returns boolean => self.base.getNonGreedy();
    function setNonGreedy(boolean b) => self.base.setNonGreedy(b);
}

public function newStarLoopEntryState() returns StarLoopEntryState {
    // False precedenceRuleDecision indicates whether s state can benefit from a precedence DFA during SLL decision making.
    BaseATNState a = new;
    a.stateNumber = ATNStateInvalidStateNumber;
    a.stateType = ATNStateStarLoopEntry;
    BaseDecisionState d = new;
    d.base = a;
    d.decision = -1; // K51
    StarLoopEntryState s = new;
    s.base = d;
    return s;
}

// LoopEndState marks the end of a * or + loop.
public distinct class LoopEndState {
    *ATNState;

    BaseATNState base = new;
    ATNState? loopBackState = ();

    public function getEpsilonOnlyTransitions() returns boolean => self.base.getEpsilonOnlyTransitions();
    public function getRuleIndex() returns int => self.base.getRuleIndex();
    public function setRuleIndex(int v) => self.base.setRuleIndex(v);
    public function getATN() returns ATN? => self.base.getATN();
    public function setATN(ATN? atn) => self.base.setATN(atn);
    public function getTransitions() returns Transition[] => self.base.getTransitions();
    public function setTransitions(Transition[] t) => self.base.setTransitions(t);
    public function getStateType() returns int => self.base.getStateType();
    public function getStateNumber() returns int => self.base.getStateNumber();
    public function setStateNumber(int stateNumber) => self.base.setStateNumber(stateNumber);
    public function getNextTokenWithinRule() returns IntervalSet? => self.base.getNextTokenWithinRule();
    public function setNextTokenWithinRule(IntervalSet? v) => self.base.setNextTokenWithinRule(v);
    public function hash() returns int => self.base.hash();
    public function toString() returns string => self.base.toString();
    public function 'equals(Collectable? other) returns boolean => self.base.'equals(other);
    function isNonGreedyExitState() returns boolean => self.base.isNonGreedyExitState();
    public function addTransition(Transition trans, int index) => self.base.addTransition(trans, index);
}

public function newLoopEndState() returns LoopEndState {
    BaseATNState a = new;
    a.stateNumber = ATNStateInvalidStateNumber;
    a.stateType = ATNStateLoopEnd;
    LoopEndState s = new;
    s.base = a;
    return s;
}

// TokensStartState is the Tokens rule start state linking to each lexer rule start state.
public distinct class TokensStartState {
    *DecisionState;

    BaseDecisionState base = new;

    public function getEpsilonOnlyTransitions() returns boolean => self.base.getEpsilonOnlyTransitions();
    public function getRuleIndex() returns int => self.base.getRuleIndex();
    public function setRuleIndex(int v) => self.base.setRuleIndex(v);
    public function getATN() returns ATN? => self.base.getATN();
    public function setATN(ATN? atn) => self.base.setATN(atn);
    public function getTransitions() returns Transition[] => self.base.getTransitions();
    public function setTransitions(Transition[] t) => self.base.setTransitions(t);
    public function getStateType() returns int => self.base.getStateType();
    public function getStateNumber() returns int => self.base.getStateNumber();
    public function setStateNumber(int stateNumber) => self.base.setStateNumber(stateNumber);
    public function getNextTokenWithinRule() returns IntervalSet? => self.base.getNextTokenWithinRule();
    public function setNextTokenWithinRule(IntervalSet? v) => self.base.setNextTokenWithinRule(v);
    public function hash() returns int => self.base.hash();
    public function toString() returns string => self.base.toString();
    public function 'equals(Collectable? other) returns boolean => self.base.'equals(other);
    function isNonGreedyExitState() returns boolean => self.base.isNonGreedyExitState();
    public function addTransition(Transition trans, int index) => self.base.addTransition(trans, index);
    function getDecision() returns int => self.base.getDecision();
    function setDecision(int b) => self.base.setDecision(b);
    function getNonGreedy() returns boolean => self.base.getNonGreedy();
    function setNonGreedy(boolean b) => self.base.setNonGreedy(b);
}

public function newTokensStartState() returns TokensStartState {
    BaseATNState a = new;
    a.stateNumber = ATNStateInvalidStateNumber;
    a.stateType = ATNStateTokenStart;
    BaseDecisionState d = new;
    d.base = a;
    d.decision = -1; // K51
    TokensStartState s = new;
    s.base = d;
    return s;
}
