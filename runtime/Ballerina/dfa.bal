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
        // K75: Java holds synchronized (s0) here; Go takes no lock.
        lock {
            DFAState s0 = <DFAState>self.getS0();
            if precedence >= s0.numEdges() {
                // Go: edges := append(s0.getEdges(), make([]*DFAState, precedence+1-s0.numEdges())...)
                DFAState?[] edges = [...(s0.getEdges() ?: [])];
                edges.setLength(precedence + 1);
                s0.setEdges(edges);
                self.setS0(s0);
            }

            s0.setIthEdge(precedence, startState);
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
