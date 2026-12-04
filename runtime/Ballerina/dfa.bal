// Copyright (c) 2012-2022 The ANTLR Project. All rights reserved.
// Use of this file is governed by the BSD 3-clause license that
// can be found in the LICENSE.txt file in the project root.

// DFA represents the Deterministic Finite Automaton used by the recognizer, including all the states it can
// reach and the transitions between them.
public class DFA {
    // atnStartState is the ATN state in which this was created
    DecisionState? atnStartState = ();

    int decision = 0;

    // states is all the DFA states. Use Map to get the old state back; Set can only
    // indicate whether it is there. Go maps implement key hash collisions and so on and are very
    // good, but the DFAState is an object and can't be used directly as the key as it can in say Java
    // amd C#, whereby if the hashcode is the same for two objects, then Equals() is called against them
    // to see if they really are the same object. Hence, we have our own map storage.
    //
    JStore? states = ();

    int numstates = 0;

    DFAState? s0 = ();

    // precedenceDfa is the backing field for isPrecedenceDfa and setPrecedenceDfa.
    // True if the DFA is for a precedence decision and false otherwise.
    boolean precedenceDfa = false;

    // getPrecedenceStartState gets the start state for the current precedence and
    // returns the start state corresponding to the specified precedence if a start
    // state exists for the specified precedence and nil otherwise. d must be a
    // precedence DFA. See also isPrecedenceDfa.
    function getPrecedenceStartState(int precedence) returns DFAState? {
        if !self.getPrecedenceDfa() {
            // K74: Go said "only precedence DFAs may contain a precedence start state"
            panic error("Only precedence DFAs may contain a precedence start state.");
        }

        // s0.edges is never nil for a precedence DFA
        DFAState?[]? edges = (<DFAState>self.getS0()).getEdges();
        if precedence < 0 || precedence >= (edges is () ? 0 : edges.length()) {
            return ();
        }

        return (<DFAState>self.getS0()).getIthEdge(precedence);
    }

    // setPrecedenceStartState sets the start state for the current precedence. d
    // must be a precedence DFA. See also isPrecedenceDfa.
    function setPrecedenceStartState(int precedence, DFAState? startState) {
        if !self.getPrecedenceDfa() {
            // K74: Go said "only precedence DFAs may contain a precedence start state"
            panic error("Only precedence DFAs may contain a precedence start state.");
        }

        if precedence < 0 {
            return;
        }

        // Synchronization on s0 here is ok. When the DFA is turned into a
        // precedence DFA, s0 will be initialized once and not updated again. s0.edges
        // is never nil for a precedence DFA.
        // K75: Java holds synchronized (s0) here; Go takes no lock. The growth and the write
        // are s0's locked method, so they lock s0 (lock decision, D190).
        DFAState s0 = <DFAState>self.getS0();
        if s0.setPrecedenceEdgeLocked(precedence, startState) {
            // Go: d.setS0(d.getS0()) after the growth, before the write; it stores the same state.
            self.setS0(s0);
        }
    }

    function getPrecedenceDfa() returns boolean {
        return self.precedenceDfa;
    }

    // setPrecedenceDfa sets whether d is a precedence DFA. If precedenceDfa differs
    // from the current DFA configuration, then d.states is cleared, the initial
    // state s0 is set to a new DFAState with an empty outgoing DFAState.edges to
    // store the start states for individual precedence values if precedenceDfa is
    // true or nil otherwise, and d.precedenceDfa is updated.
    function setPrecedenceDfa(boolean precedenceDfa) {
        if self.getPrecedenceDfa() != precedenceDfa {
            self.states = (); // Lazy initialize
            self.numstates = 0;

            if precedenceDfa {
                DFAState precedenceState = newDFAState(-1, newATNConfigSet(false));
                precedenceState.setEdges([]);
                precedenceState.isAcceptState = false;
                precedenceState.requiresFullContext = false;
                self.setS0(precedenceState);
            } else {
                self.setS0(());
            }

            self.precedenceDfa = precedenceDfa;
        }
    }

    // Len returns the number of states in d. We use this instead of accessing states directly so that we can implement lazy
    // instantiation of the states JMap.
    public function len() returns int {
        JStore? states = self.states;
        if states is () {
            return 0;
        }
        return states.len();
    }

    // Get returns a state that matches s if it is present in the DFA state set. We defer to this
    // function instead of accessing states directly so that we can implement lazy instantiation of the states JMap.
    public function get(DFAState s) returns [DFAState?, boolean] {
        JStore? states = self.states;
        if states is () {
            return [(), false];
        }
        var [v, ok] = states.get(s);
        return [<DFAState?>v, ok];
    }

    public function put(DFAState s) returns [DFAState?, boolean] {
        JStore? states = self.states;
        if states is () {
            states = newJStore(dfaStateEqInst, DFAStateCollection, "DFA via DFA.Put");
            self.states = states;
        }
        var [v, ok] = (<JStore>states).put(s);
        return [<DFAState?>v, ok];
    }

    function getS0() returns DFAState? {
        return self.s0;
    }

    // Lock decision (PORTING.md section 8, D188): the regions that Go guards with atn.stateMu
    // and Java with synchronized (dfa.states) are locked methods of the DFA. A lock statement
    // locks the receiver only if it reaches no module variable, directly or through the
    // functions it calls (E55, E57).

    // getS0Locked reads s0 under the lock, as Go's LexerATNSimulator.Match does under
    // atn.stateMu.RLock (lexer_atn_simulator.go:101-103); Java takes no lock there because
    // Java's DFA.s0 is volatile. Both getS0Locked and setS0Locked reach no module variable,
    // so both acquire this DFA's own lock and establish a happens-before edge for publishing s0
    // (R-2b-3, D188).
    function getS0Locked() returns DFAState? {
        lock {
            return self.getS0();
        }
    }

    // setS0Locked writes s0 under this DFA's own lock, pairing with getS0Locked (R-2b-3, D188).
    function setS0Locked(DFAState? s) {
        lock {
            self.setS0(s);
        }
    }

    // addLexerDFAState is the region of LexerATNSimulator.addDFAState that Go guards with
    // atn.stateMu (lexer_atn_simulator.go:588-611) and Java with synchronized (dfa.states):
    // proposed's configs are configs. get and put reach module variables (dfaStateEqInst and
    // what the configurations' hashing and equality read), so the statement locks those
    // variables: it excludes every DFA's addLexerDFAState, not only this DFA's (E57).
    // s0 is published afterward through setS0Locked so getS0Locked sees a happens-before edge
    // without nesting the two locks (R-2b-3).
    function addLexerDFAState(DFAState proposed0, ATNConfigSet configs, boolean suppressEdge) returns DFAState {
        DFAState proposed = proposed0;
        lock {
            var [existing, present] = self.get(proposed);
            if present {

                // This state was already present, so just return it.
                //
                proposed = <DFAState>existing;
            } else {

                // We need to add the new state
                //
                proposed.stateNumber = self.len();
                configs.readOnly = true;
                configs.configLookup = (); // Not needed now
                proposed.configs = configs;
                _ = self.put(proposed);
            }
        }
        if !suppressEdge {
            self.setS0Locked(proposed);
        }
        return proposed;
    }

    // addParserDFAState is the region of ParserATNSimulator.addDFAState that Go's callers guard
    // with atn.stateMu (parser_atn_simulator.go:150-168, 1562-1564) and Java guards with
    // synchronized (dfa.states) (D218): look d up, else number it,
    // optimize and freeze its configurations, and add it. It returns the state in the DFA and
    // whether it was already there. get, put and optimizeConfigs reach module variables, so,
    // like addLexerDFAState, the statement locks those variables (E57).
    function addParserDFAState(DFAState d, BaseATNSimulator interpreter) returns [DFAState, boolean] {
        lock {
            var [existing, present] = self.get(d);
            if present {
                return [<DFAState>existing, true];
            }

            // The state will be added if not already there or we will be given back the existing state struct
            // if it is present.
            //
            d.stateNumber = self.len();
            if !d.configs.readOnly {
                d.configs.optimizeConfigs(interpreter);
                d.configs.readOnly = true;
                d.configs.configLookup = ();
            }
            _ = self.put(d);
            return [d, false];
        }
    }

    function setS0(DFAState? s) {
        self.s0 = s;
    }

    // sortedStates returns the states in d sorted by their state number, or an empty set if d.states is nil.
    function sortedStates() returns DFAState[] {
        JStore? states = self.states;
        if states is () {
            return [];
        }
        any[] vs = states.sortedSlice(function(any i, any j) returns boolean {
            return (<DFAState>i).stateNumber < (<DFAState>j).stateNumber;
        });

        DFAState[] sorted = [];
        foreach any v in vs {
            sorted.push(<DFAState>v);
        }
        return sorted;
    }

    public function toString(string[]? literalNames, string[]? symbolicNames) returns string {
        if self.getS0() is () {
            return "";
        }

        return newDFASerializer(self, literalNames, symbolicNames).toString();
    }

    public function toLexerString() returns string {
        if self.getS0() is () {
            return "";
        }

        return newLexerDFASerializer(self).toString();
    }
}

public function newDFA(DecisionState? atnStartState, int decision) returns DFA {
    DFA dfa = new;
    dfa.atnStartState = atnStartState;
    dfa.decision = decision;
    dfa.states = (); // Lazy initialize
    if atnStartState is StarLoopEntryState && atnStartState.precedenceRuleDecision {
        dfa.precedenceDfa = true;
        DFAState s0 = newDFAState(-1, newATNConfigSet(false));
        dfa.s0 = s0;
        s0.isAcceptState = false;
        s0.requiresFullContext = false;
    }
    return dfa;
}
