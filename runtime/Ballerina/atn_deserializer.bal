// Copyright (c) 2012-2022 The ANTLR Project. All rights reserved.
// Use of this file is governed by the BSD 3-clause license that
// can be found in the LICENSE.txt file in the project root.

const int serializedVersion = 4;

class loopEndStateIntPair {
    // Go: item0 *LoopEndState; the object type, because a class field typed with a class
    // that includes an object type, in a file sorting before atn_simulator.bal, triggers
    // E40 (E50, D157)
    ATNState? item0 = ();
    int item1 = 0;
}

class blockStartStateIntPair {
    BlockStartState? item0 = ();
    int item1 = 0;
}

public class ATNDeserializer {
    ATNDeserializationOptions? options = ();
    int[] data = [];
    int pos = 0;

    public function deserialize(int[] data) returns ATN {
        self.data = data;
        self.pos = 0;
        self.checkVersion();

        ATN atn = self.readATN();

        self.readStates(atn);
        self.readRules(atn);
        self.readModes(atn);

        IntervalSet[] sets = self.readSets(atn, ());

        self.readEdges(atn, sets);
        self.readDecisions(atn);
        self.readLexerActions(atn);
        self.markPrecedenceDecisions(atn);
        self.verifyATN(atn);

        if (<ATNDeserializationOptions>self.options).generateRuleBypassTransitions() && atn.grammarType == ATNTypeParser {
            self.generateRuleBypassTransitions(atn);
            // Re-verify after modification
            self.verifyATN(atn);
        }

        return atn;

    }

    function checkVersion() {
        int version = self.readInt();

        if version != serializedVersion {
            panic error("Could not deserialize ATN with version " + version.toString() + " (expected " + serializedVersion.toString() + ").");
        }
    }

    function readATN() returns ATN {
        int grammarType = self.readInt();
        int maxTokenType = self.readInt();

        // K30: Go's grammar type is not checked
        return newATN(grammarType, maxTokenType);
    }

    function readStates(ATN atn) {
        int nstates = self.readInt();

        // Allocate worst case size.
        loopEndStateIntPair[] loopBackStateNumbers = [];
        blockStartStateIntPair[] endStateNumbers = [];

        // Preallocate states slice.
        atn.states = [];

        foreach int i in 0 ..< nstates {
            int stype = self.readInt();

            // Ignore bad types of states
            if stype == ATNStateInvalidType {
                atn.addState(());
                continue;
            }

            int ruleIndex = self.readInt();

            ATNState? s = self.stateFactory(stype, ruleIndex);

            if stype == ATNStateLoopEnd {
                int loopBackStateNumber = self.readInt();

                loopEndStateIntPair pair = new;
                pair.item0 = <LoopEndState>s;
                pair.item1 = loopBackStateNumber;
                loopBackStateNumbers.push(pair);
            } else if s is BlockStartState {
                BlockStartState s2 = s;
                int endStateNumber = self.readInt();

                blockStartStateIntPair pair = new;
                pair.item0 = s2;
                pair.item1 = endStateNumber;
                endStateNumbers.push(pair);
            }

            atn.addState(s);
        }

        // Delay the assignment of loop back and end states until we know all the state
        // instances have been initialized
        foreach loopEndStateIntPair pair in loopBackStateNumbers {
            LoopEndState item0 = <LoopEndState>pair.item0;
            item0.loopBackState = atn.states[pair.item1];
        }

        foreach blockStartStateIntPair pair in endStateNumbers {
            (<BlockStartState>pair.item0).setEndState(<BlockEndState>atn.states[pair.item1]);
        }

        int numNonGreedyStates = self.readInt();
        foreach int j in 0 ..< numNonGreedyStates {
            int stateNumber = self.readInt();

            (<DecisionState>atn.states[stateNumber]).setNonGreedy(true);
        }

        int numPrecedenceStates = self.readInt();
        foreach int j in 0 ..< numPrecedenceStates {
            int stateNumber = self.readInt();

            RuleStartState startState = <RuleStartState>atn.states[stateNumber];
            startState.isPrecedenceRule = true;
        }
    }

    function readRules(ATN atn) {
        int nrules = self.readInt();

        if atn.grammarType == ATNTypeLexer {
            int[] ruleToTokenType = [];
            ruleToTokenType.setLength(nrules);
            atn.ruleToTokenType = ruleToTokenType;
        }

        ATNState?[] ruleToStartState = [];
        ruleToStartState.setLength(nrules);
        atn.ruleToStartState = ruleToStartState;

        foreach int i in 0 ..< atn.ruleToStartState.length() {
            int s = self.readInt();
            RuleStartState startState = <RuleStartState>atn.states[s];

            atn.ruleToStartState[i] = startState;

            if atn.grammarType == ATNTypeLexer {
                int tokenType = self.readInt();

                atn.ruleToTokenType[i] = tokenType;
            }
        }

        ATNState?[] ruleToStopState = [];
        ruleToStopState.setLength(nrules);
        atn.ruleToStopState = ruleToStopState;

        foreach ATNState? state in atn.states {
            if state is RuleStopState {
                RuleStopState s2 = state;
                atn.ruleToStopState[s2.base.ruleIndex] = s2;
                RuleStartState startState = <RuleStartState>atn.ruleToStartState[s2.base.ruleIndex];
                startState.stopState = s2;
            }
        }
    }

    function readModes(ATN atn) {
        int nmodes = self.readInt();
        ATNState?[] modeToStartState = [];
        modeToStartState.setLength(nmodes);
        atn.modeToStartState = modeToStartState;

        foreach int i in 0 ..< atn.modeToStartState.length() {
            int s = self.readInt();

            atn.modeToStartState[i] = <TokensStartState>atn.states[s];
        }
    }

    function readSets(ATN _p1, IntervalSet[]? sets0) returns IntervalSet[] {
        IntervalSet[] sets = (sets0 is ()) ? [] : sets0;
        int m = self.readInt();

        // Preallocate the needed capacity.
        // Go: if cap(sets)-len(sets) < m { isets := make([]*IntervalSet, len(sets), len(sets)+m); copy(isets, sets); sets = isets }
        // (capacity only; push below grows the array)

        foreach int i in 0 ..< m {
            IntervalSet iset = newIntervalSet();

            sets.push(iset);

            int n = self.readInt();
            int containsEOF = self.readInt();

            if containsEOF != 0 {
                iset.addOne(-1);
            }

            foreach int j in 0 ..< n {
                int i1 = self.readInt();
                int i2 = self.readInt();

                iset.addRange(i1, i2);
            }
        }

        return sets;
    }

    function readEdges(ATN atn, IntervalSet[] sets) {
        int nedges = self.readInt();

        foreach int i in 0 ..< nedges {
            int src = self.readInt();
            int trg = self.readInt();
            int ttype = self.readInt();
            int arg1 = self.readInt();
            int arg2 = self.readInt();
            int arg3 = self.readInt();
            Transition trans = self.edgeFactory(atn, ttype, src, trg, arg1, arg2, arg3, sets);
            ATNState? srcState = atn.states[src];

            (<ATNState>srcState).addTransition(trans, -1);
        }

        // Edges for rule stop states can be derived, so they are not serialized
        foreach ATNState? state in atn.states {
            foreach Transition t in (<ATNState>state).getTransitions() {
                if t !is RuleTransition {
                    continue;
                }
                RuleTransition rt = t;

                int outermostPrecedenceReturn = -1;

                if (<RuleStartState>atn.ruleToStartState[(<ATNState>rt.getTarget()).getRuleIndex()]).isPrecedenceRule {
                    if rt.precedence == 0 {
                        outermostPrecedenceReturn = (<ATNState>rt.getTarget()).getRuleIndex();
                    }
                }

                EpsilonTransition trans = newEpsilonTransition(rt.followState, outermostPrecedenceReturn);

                (<ATNState>atn.ruleToStopState[(<ATNState>rt.getTarget()).getRuleIndex()]).addTransition(trans, -1);
            }
        }

        foreach ATNState? state in atn.states {
            if state is BlockStartState {
                BlockStartState s2 = state;
                // We need to know the end state to set its start state
                if s2.getEndState() is () {
                    panic error("IllegalState");
                }

                // Block end states can only be associated to a single block start state
                if (<BlockEndState>s2.getEndState()).startState !is () {
                    panic error("IllegalState");
                }

                BlockEndState endState = <BlockEndState>s2.getEndState();
                endState.startState = state;
            }

            if state is PlusLoopbackState {
                PlusLoopbackState s2 = state;
                foreach Transition t in s2.getTransitions() {
                    ATNState? target = t.getTarget();
                    if target is PlusBlockStartState {
                        PlusBlockStartState t2 = target;
                        t2.loopBackState = state;
                    }
                }
            } else if state is StarLoopbackState {
                StarLoopbackState s2 = state;
                foreach Transition t in s2.getTransitions() {
                    ATNState? target = t.getTarget();
                    if target is StarLoopEntryState {
                        StarLoopEntryState t2 = target;
                        t2.loopBackState = state;
                    }
                }
            }
        }
    }

    function readDecisions(ATN atn) {
        int ndecisions = self.readInt();

        foreach int i in 0 ..< ndecisions {
            int s = self.readInt();
            DecisionState decState = <DecisionState>atn.states[s];

            atn.decisionToState.push(decState);
            decState.setDecision(i);
        }
    }

    function readLexerActions(ATN atn) {
        if atn.grammarType == ATNTypeLexer {
            int count = self.readInt();

            LexerAction?[] lexerActions = [];
            lexerActions.setLength(count);
            atn.lexerActions = lexerActions;

            foreach int i in 0 ..< atn.lexerActions.length() {
                int actionType = self.readInt();
                int data1 = self.readInt();
                int data2 = self.readInt();
                atn.lexerActions[i] = self.lexerActionFactory(actionType, data1, data2);
            }
        }
    }

    function generateRuleBypassTransitions(ATN atn) {
        int count = atn.ruleToStartState.length();

        foreach int i in 0 ..< count {
            // K101: Go's write panics on a parser ATN, whose ruleToTokenType is nil; a
            // Ballerina int[] grows instead (E5b), so the bound is tested as Go's write does.
            if i >= atn.ruleToTokenType.length() {
                panic error("index out of range [" + i.toString() + "] with length " + atn.ruleToTokenType.length().toString());
            }
            atn.ruleToTokenType[i] = atn.maxTokenType + i + 1;
        }

        foreach int i in 0 ..< count {
            self.generateRuleBypassTransition(atn, i);
        }
    }

    function generateRuleBypassTransition(ATN atn, int idx) {
        BasicBlockStartState bypassStart = newBasicBlockStartState();

        bypassStart.base.base.base.ruleIndex = idx;
        atn.addState(bypassStart);

        BlockEndState bypassStop = newBlockEndState();

        bypassStop.base.ruleIndex = idx;
        atn.addState(bypassStop);

        bypassStart.base.endState = bypassStop;

        _ = atn.defineDecisionState(bypassStart.base.base);

        bypassStop.startState = bypassStart;

        Transition? excludeTransition = ();
        ATNState? endState = ();

        if (<RuleStartState>atn.ruleToStartState[idx]).isPrecedenceRule {
            // Wrap from the beginning of the rule to the StarLoopEntryState
            endState = ();

            int i = 0;
            while i < atn.states.length() {
                ATNState state = <ATNState>atn.states[i];

                if self.stateIsEndStateFor(state, idx) !is () {
                    endState = state;
                    excludeTransition = (<ATNState>(<StarLoopEntryState>state).loopBackState).getTransitions()[0];

                    break;
                }
                i += 1;
            }

            if excludeTransition is () {
                panic error("Couldn't identify final state of the precedence rule prefix section.");
            }
        } else {
            endState = atn.ruleToStopState[idx];
        }

        // All non-excluded transitions that currently target end state need to target
        // blockEnd instead
        int i = 0;
        while i < atn.states.length() {
            ATNState state = <ATNState>atn.states[i];

            int j = 0;
            while j < state.getTransitions().length() {
                Transition transition = state.getTransitions()[j];

                if transition === excludeTransition {
                    j += 1;
                    continue;
                }

                if transition.getTarget() === endState {
                    transition.setTarget(bypassStop);
                }
                j += 1;
            }
            i += 1;
        }

        // All transitions leaving the rule start state need to leave blockStart instead
        RuleStartState ruleToStartState = <RuleStartState>atn.ruleToStartState[idx];
        int count = ruleToStartState.getTransitions().length();

        // K101: Go never decrements count, so this loop doesn't end once entered
        while count > 0 {
            bypassStart.addTransition(ruleToStartState.getTransitions()[count - 1], -1);
            ruleToStartState.setTransitions([ruleToStartState.getTransitions()[ruleToStartState.getTransitions().length() - 1]]);
        }

        // Link the new states
        (<ATNState>atn.ruleToStartState[idx]).addTransition(newEpsilonTransition(bypassStart, -1), -1);
        bypassStop.addTransition(newEpsilonTransition(endState, -1), -1);

        BasicState MatchState = newBasicState();

        atn.addState(MatchState);
        MatchState.addTransition(newAtomTransition(bypassStop, atn.ruleToTokenType[idx]), -1);
        bypassStart.addTransition(newEpsilonTransition(MatchState, -1), -1);
    }

    function stateIsEndStateFor(ATNState state, int idx) returns ATNState? {
        if state.getRuleIndex() != idx {
            return ();
        }

        if state !is StarLoopEntryState {
            return ();
        }

        ATNState maybeLoopEndState = <ATNState>state.getTransitions()[state.getTransitions().length() - 1].getTarget();

        if maybeLoopEndState !is LoopEndState {
            return ();
        }

        boolean ok = maybeLoopEndState.getTransitions()[0].getTarget() is RuleStopState;

        if maybeLoopEndState.base.epsilonOnlyTransitions && ok {
            return state;
        }

        return ();
    }

    // markPrecedenceDecisions analyzes the StarLoopEntryState states in the
    // specified ATN to set the StarLoopEntryState.precedenceRuleDecision field to
    // the correct value.
    function markPrecedenceDecisions(ATN atn) {
        foreach ATNState? state in atn.states {
            if state !is StarLoopEntryState {
                continue;
            }

            // We analyze the [ATN] to determine if an ATN decision state is the
            // decision for the closure block that determines whether a
            // precedence rule should continue or complete.
            if (<RuleStartState>atn.ruleToStartState[state.getRuleIndex()]).isPrecedenceRule {
                ATNState maybeLoopEndState = <ATNState>state.getTransitions()[state.getTransitions().length() - 1].getTarget();

                if maybeLoopEndState is LoopEndState {
                    LoopEndState s3 = maybeLoopEndState;
                    boolean ok2 = maybeLoopEndState.getTransitions()[0].getTarget() is RuleStopState;

                    if s3.base.epsilonOnlyTransitions && ok2 {
                        state.precedenceRuleDecision = true;
                    }
                }
            }
        }
    }

    // K100: Go's type switch kept; Java tests each type in turn.
    function verifyATN(ATN atn) {
        if !(<ATNDeserializationOptions>self.options).verifyATN() {
            return;
        }

        // Verify assumptions
        foreach ATNState? state in atn.states {
            if state is () {
                continue;
            }

            self.checkCondition(state.getEpsilonOnlyTransitions() || state.getTransitions().length() <= 1, "");

            if state is PlusBlockStartState {
                PlusBlockStartState s2 = state;
                self.checkCondition(s2.loopBackState !is (), "");

            } else if state is StarLoopEntryState {
                StarLoopEntryState s2 = state;
                self.checkCondition(s2.loopBackState !is (), "");
                self.checkCondition(s2.getTransitions().length() == 2, "");

                ATNState? target0 = s2.base.base.transitions[0].getTarget();
                if target0 is StarBlockStartState {
                    boolean ok = s2.base.base.transitions[1].getTarget() is LoopEndState;

                    self.checkCondition(ok, "");
                    self.checkCondition(!s2.base.nonGreedy, "");

                } else if target0 is LoopEndState {
                    boolean ok = s2.base.base.transitions[1].getTarget() is StarBlockStartState;

                    self.checkCondition(ok, "");
                    self.checkCondition(s2.base.nonGreedy, "");

                } else {
                    panic error("IllegalState");
                }

            } else if state is StarLoopbackState {
                self.checkCondition(state.getTransitions().length() == 1, "");

                boolean ok = state.getTransitions()[0].getTarget() is StarLoopEntryState;

                self.checkCondition(ok, "");

            } else if state is LoopEndState {
                LoopEndState s2 = state;
                self.checkCondition(s2.loopBackState !is (), "");

            } else if state is RuleStartState {
                RuleStartState s2 = state;
                self.checkCondition(s2.stopState !is (), "");

            } else if state is BlockStartState {
                BlockStartState s2 = state;
                self.checkCondition(s2.getEndState() !is (), "");

            } else if state is BlockEndState {
                BlockEndState s2 = state;
                self.checkCondition(s2.startState !is (), "");

            } else if state is DecisionState {
                DecisionState s2 = state;
                self.checkCondition(s2.getTransitions().length() <= 1 || s2.getDecision() >= 0, "");

            } else {
                ATNState s2 = state;
                boolean ok = s2 is RuleStopState;

                self.checkCondition(s2.getTransitions().length() <= 1 || ok, "");
            }
        }
    }

    function checkCondition(boolean condition, string message0) {
        string message = message0;
        if !condition {
            if message == "" {
                message = "IllegalState";
            }

            panic error(message);
        }
    }

    function readInt() returns int {
        int v = self.data[self.pos];

        self.pos += 1;

        return v; // data is 32 bits but int is at least that big
    }

    function edgeFactory(ATN atn, int typeIndex, int _p3, int trg, int arg1, int arg2, int arg3, IntervalSet[] sets) returns Transition {
        ATNState? target = atn.states[trg];

        match typeIndex {
            TransitionEPSILON => {
                return newEpsilonTransition(target, -1);
            }

            TransitionRANGE => {
                if arg3 != 0 {
                    return newRangeTransition(target, TokenEOF, arg2);
                }

                return newRangeTransition(target, arg1, arg2);
            }

            TransitionRULE => {
                return newRuleTransition(atn.states[arg1], arg2, arg3, target);
            }

            TransitionPREDICATE => {
                return newPredicateTransition(target, arg1, arg2, arg3 != 0);
            }

            TransitionPRECEDENCE => {
                return newPrecedencePredicateTransition(target, arg1);
            }

            TransitionATOM => {
                if arg3 != 0 {
                    return newAtomTransition(target, TokenEOF);
                }

                return newAtomTransition(target, arg1);
            }

            TransitionACTION => {
                return newActionTransition(target, arg1, arg2, arg3 != 0);
            }

            TransitionSET => {
                return newSetTransition(target, sets[arg1]);
            }

            TransitionNOTSET => {
                return newNotSetTransition(target, sets[arg1]);
            }

            TransitionWILDCARD => {
                return newWildcardTransition(target);
            }
        }

        panic error("The specified transition type is not valid.");
    }

    function stateFactory(int typeIndex, int ruleIndex) returns ATNState? {
        ATNState? s = ();

        match typeIndex {
            ATNStateInvalidType => {
                return ();
            }

            ATNStateBasic => {
                s = newBasicState();
            }

            ATNStateRuleStart => {
                s = newRuleStartState();
            }

            ATNStateBlockStart => {
                s = newBasicBlockStartState();
            }

            ATNStatePlusBlockStart => {
                s = newPlusBlockStartState();
            }

            ATNStateStarBlockStart => {
                s = newStarBlockStartState();
            }

            ATNStateTokenStart => {
                s = newTokensStartState();
            }

            ATNStateRuleStop => {
                s = newRuleStopState();
            }

            ATNStateBlockEnd => {
                s = newBlockEndState();
            }

            ATNStateStarLoopBack => {
                s = newStarLoopbackState();
            }

            ATNStateStarLoopEntry => {
                s = newStarLoopEntryState();
            }

            ATNStatePlusLoopBack => {
                s = newPlusLoopbackState();
            }

            ATNStateLoopEnd => {
                s = newLoopEndState();
            }

            _ => {
                panic error("state type " + typeIndex.toString() + " is invalid");
            }
        }

        (<ATNState>s).setRuleIndex(ruleIndex);

        return s;
    }

    function lexerActionFactory(int typeIndex, int data1, int data2) returns LexerAction {
        match typeIndex {
            LexerActionTypeChannel => {
                return newLexerChannelAction(data1);
            }

            LexerActionTypeCustom => {
                return newLexerCustomAction(data1, data2);
            }

            LexerActionTypeMode => {
                return newLexerModeAction(data1);
            }

            LexerActionTypeMore => {
                return LexerMoreActionINSTANCE;
            }

            LexerActionTypePopMode => {
                return LexerPopModeActionINSTANCE;
            }

            LexerActionTypePushMode => {
                return newLexerPushModeAction(data1);
            }

            LexerActionTypeSkip => {
                return LexerSkipActionINSTANCE;
            }

            LexerActionTypeType => {
                return newLexerTypeAction(data1);
            }

            _ => {
                panic error("lexer action " + typeIndex.toString() + " is invalid");
            }
        }
    }
}

public function newATNDeserializer(ATNDeserializationOptions? options0) returns ATNDeserializer {
    // Go: if options == nil { options = &defaultATNDeserializationOptions }
    ATNDeserializationOptions options = options0 is () ? defaultATNDeserializationOptions_ : options0;

    ATNDeserializer d = new;
    d.options = options;
    return d;
}

//goland:noinspection GoUnusedFunction
function stringInSlice(string a, string[] list) returns int {
    foreach int i in 0 ..< list.length() {
        string b = list[i];
        if b == a {
            return i;
        }
    }

    return -1;
}
