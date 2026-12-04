// Copyright (c) 2012-2022 The ANTLR Project. All rights reserved.
// Use of this file is governed by the BSD 3-clause license that
// can be found in the LICENSE.txt file in the project root.

// PredPrediction maps a predicate to a predicted alternative.
public class PredPrediction {
    int alt = 0;
    SemanticContext? pred = ();

    public function toString() returns string {
        return "(" + sprint(self.pred) + ", " + self.alt.toString() + ")";
    }
}

public function newPredPrediction(SemanticContext? pred, int alt) returns PredPrediction {
    PredPrediction p = new;
    p.alt = alt;
    p.pred = pred;
    return p;
}

// DFAState represents a set of possible [ATN] configurations. As Aho, Sethi,
// Ullman p. 117 says: "The DFA uses its state to keep track of all possible
// states the ATN can be in after reading each input symbol. That is to say,
// after reading input a1, a2,..an, the DFA is in a state that represents the
// subset T of the states of the ATN that are reachable from the ATN's start
// state along some path labeled a1a2..an."
//
// In conventional NFA-to-DFA conversion, therefore, the subset T would be a bitset representing the set of
// states the [ATN] could be in. We need to track the alt predicted by each state
// as well, however. More importantly, we need to maintain a stack of states,
// tracking the closure operations as they jump from rule to rule, emulating
// rule invocations (method calls). I have to add a stack to simulate the proper
// lookahead sequences for the underlying LL grammar from which the ATN was
// derived.
//
// I use a set of [ATNConfig] objects, not simple states. An [ATNConfig] is both a
// state (ala normal conversion) and a [RuleContext] describing the chain of rules
// (if any) followed to arrive at that state.
//
// A [DFAState] may have multiple references to a particular state, but with
// different [ATN] contexts (with same or different alts) meaning that state was
// reached via a different set of rule invocations.
public class DFAState {
    // No *Collectable: DFA, which IATNSimulator's methods name, holds DFAState fields
    // (E40, section 3.2 exception); it is a Collectable by its members.

    int stateNumber = 0;
    // Never nil: NewDFAState always sets it, so it starts as an empty set.
    ATNConfigSet configs = new;

    // edges elements point to the target of the symbol. Shift up by 1 so (-1)
    // Token.EOF maps to the first element.
    DFAState?[]? edges = ();

    boolean isAcceptState = false;

    // prediction is the 'ttype' we match or alt we predict if the state is 'accept'.
    // Set to ATN.INVALID_ALT_NUMBER when predicates != nil or
    // requiresFullContext.
    int prediction = 0;

    LexerActionExecutor? lexerActionExecutor = ();

    // requiresFullContext indicates it was created during an SLL prediction that
    // discovered a conflict between the configurations in the state. Future
    // ParserATNSimulator.execATN invocations immediately jump doing
    // full context prediction if true.
    boolean requiresFullContext = false;

    // predicates is the predicates associated with the ATN configurations of the
    // DFA state during SLL parsing. When we have predicates, requiresFullContext
    // is false, since full context prediction evaluates predicates on-the-fly. If
    // d is
    // not nil, then prediction is ATN.INVALID_ALT_NUMBER.
    //
    // We only use these for non-requiresFullContext but conflicting states. That
    // means we know from the context (it's $ or we don't dip into outer context)
    // that it's an ambiguity not a conflict.
    //
    // This list is computed by
    // ParserATNSimulator.predicateDFAState.
    PredPrediction[]? predicates = ();

    // GetAltSet gets the set of all alts mentioned by all ATN configurations in d.
    public function getAltSet() returns int[]? {
        int[] alts = [];

        // Go tests d.configs != nil here; configs is never nil (see the field).
        foreach ATNConfig c in self.configs.configs {
            alts.push(c.getAlt());
        }

        if alts.length() == 0 {
            return ();
        }

        return alts;
    }

    function getEdges() returns DFAState?[]? {
        return self.edges;
    }

    function numEdges() returns int {
        DFAState?[]? edges = self.edges;
        return edges is () ? 0 : edges.length();
    }

    function getIthEdge(int i) returns DFAState? {
        return (<DFAState?[]>self.edges)[i];
    }

    function setEdges(DFAState?[]? newEdges) {
        self.edges = newEdges;
    }

    function setIthEdge(int i, DFAState? edge) {
        DFAState?[] edges = <DFAState?[]>self.edges;
        edges[i] = edge;
    }

    // Lock decision (PORTING.md section 8, D189, D190): the edge reads and writes that Go
    // guards with atn.edgeMu and Java with synchronized (state) are locked methods of the
    // state. Their lock statements reach no module variable, so each locks this state, and
    // they exclude each other on one state (E55, E57). Callers keep module variables out of
    // them (the edge bounds are passed in).

    // getEdgeLocked returns edge i, or nil when the state has no edges or i is past their end.
    // The lexer's getExistingTargetState tests only for no edges (lexer_atn_simulator.go:217-
    // 222); its edges always hold every index it asks for. The parser's also tests the end
    // (parser_atn_simulator.go:329-335).
    function getEdgeLocked(int i) returns DFAState? {
        lock {
            DFAState?[]? edges = self.getEdges();
            if edges is () || i >= edges.length() {
                return ();
            }
            return self.getIthEdge(i);
        }
    }

    // setEdgeLocked makes room for size edges when the state has none, then sets edge i to
    // edge (the lexer's and the parser's addDFAEdge, lexer_atn_simulator.go:553-561,
    // parser_atn_simulator.go:1568-1573).
    function setEdgeLocked(int i, DFAState? edge, int size) {
        lock {
            if self.getEdges() is () {
                DFAState?[] edges = [];
                edges.setLength(size);
                self.setEdges(edges);
            }
            self.setIthEdge(i, edge);
        }
    }

    // setPrecedenceEdgeLocked grows the edges to precedence+1 when they are shorter, then sets
    // edge precedence to startState (DFA.setPrecedenceStartState, dfa.go:78-86). It returns
    // whether it grew them.
    function setPrecedenceEdgeLocked(int precedence, DFAState? startState) returns boolean {
        lock {
            boolean grew = false;
            if precedence >= self.numEdges() {
                // Go: edges := append(s0.getEdges(), make([]*DFAState, precedence+1-s0.numEdges())...)
                DFAState?[] edges = [...(self.getEdges() ?: [])];
                edges.setLength(precedence + 1);
                self.setEdges(edges);
                grew = true;
            }
            self.setIthEdge(precedence, startState);
            return grew;
        }
    }

    function setPrediction(int v) {
        self.prediction = v;
    }

    public function toString() returns string {
        string s = "";
        if self.isAcceptState {
            PredPrediction[]? predicates = self.predicates;
            if predicates !is () {
                // K70: Java's Arrays.toString separates the predictions with ", ";
                // Go's fmt.Sprint separated them with a space.
                string[] ps = [];
                foreach PredPrediction p in predicates {
                    ps.push(p.toString());
                }
                s = "=>[" + string:'join(", ", ...ps) + "]";
            } else {
                s = "=>" + self.prediction.toString();
            }
        }

        return self.stateNumber.toString() + ":" + self.configs.toString() + s;
    }

    public function hash() returns int {
        int h = murmurInit(7);
        h = murmurUpdate(h, self.configs.hash());
        return murmurFinish(h, 1);
    }

    // Equals returns whether d equals other. Two DFAStates are equal if their ATN
    // configuration sets are the same. This method is used to see if a state
    // already exists.
    //
    // Because the number of alternatives and number of ATN configurations are
    // finite, there is a finite number of DFA states that can be processed. This is
    // necessary to show that the algorithm terminates.
    //
    // Cannot test the DFA state numbers here because in
    // ParserATNSimulator.addDFAState we need to know if any other state exists that
    // has d exact set of ATN configurations. The stateNumber is irrelevant.
    public function 'equals(Collectable? o) returns boolean {
        if self === o {
            return true;
        }

        return self.configs.'equals((<DFAState>o).configs);
    }
}

public function newDFAState(int stateNumber, ATNConfigSet? configs0) returns DFAState {
    // Go: if configs == nil { configs = NewATNConfigSet(false) } (E44)
    ATNConfigSet configs = configs0 is () ? newATNConfigSet(false) : configs0;

    DFAState d = new;
    d.configs = configs;
    d.stateNumber = stateNumber;
    return d;
}
