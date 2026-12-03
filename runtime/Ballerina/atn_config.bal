// Copyright (c) 2012-2022 The ANTLR Project. All rights reserved.
// Use of this file is governed by the BSD 3-clause license that
// can be found in the LICENSE.txt file in the project root.

const int lexerConfig = 0; // Indicates that this ATNConfig is for a lexer
const int parserConfig = 1; // Indicates that this ATNConfig is for a parser

// ATNConfig is a tuple: (ATN state, predicted alt, syntactic, semantic
// context). The syntactic context is a graph-structured stack node whose
// path(s) to the root is the rule invocation(s) chain used to arrive in the
// state. The semantic context is the tree of semantic predicates encountered
// before reaching an ATN state.
public class ATNConfig {
    // No *Collectable: ATNConfigSet, which appears in ErrorListener's method signatures,
    // holds ATNConfig fields, so this class must include no object type (E40); it is a
    // Collectable by its members.

    boolean precedenceFilterSuppressed = false;
    ATNState? state = ();
    int alt = 0;
    PredictionContext? context = ();
    SemanticContext? semanticContext = ();
    int reachesIntoOuterContext = 0;
    int cType = 0; // lexerConfig or parserConfig
    LexerActionExecutor? lexerActionExecutor = ();
    boolean passedThroughNonGreedyDecision = false;

    public function initATNConfig(ATNConfig c, ATNState? state, int alt, PredictionContext? context, SemanticContext? semanticContext) {

        self.state = state;
        self.alt = alt;
        self.context = context;
        self.semanticContext = semanticContext;
        self.reachesIntoOuterContext = c.getReachesIntoOuterContext();
        self.precedenceFilterSuppressed = c.getPrecedenceFilterSuppressed();
    }

    function getPrecedenceFilterSuppressed() returns boolean {
        return self.precedenceFilterSuppressed;
    }

    function setPrecedenceFilterSuppressed(boolean v) {
        self.precedenceFilterSuppressed = v;
    }

    // GetState returns the ATN state associated with this configuration
    public function getState() returns ATNState? {
        return self.state;
    }

    // GetAlt returns the alternative associated with this configuration
    public function getAlt() returns int {
        return self.alt;
    }

    // SetContext sets the rule invocation stack associated with this configuration
    public function setContext(PredictionContext? v) {
        self.context = v;
    }

    // GetContext returns the rule invocation stack associated with this configuration
    public function getContext() returns PredictionContext? {
        return self.context;
    }

    // GetSemanticContext returns the semantic context associated with this configuration
    public function getSemanticContext() returns SemanticContext? {
        return self.semanticContext;
    }

    // GetReachesIntoOuterContext returns the count of references to an outer context from this configuration
    public function getReachesIntoOuterContext() returns int {
        return self.reachesIntoOuterContext;
    }

    // SetReachesIntoOuterContext sets the count of references to an outer context from this configuration
    public function setReachesIntoOuterContext(int v) {
        self.reachesIntoOuterContext = v;
    }

    // Equals is the default comparison function for an ATNConfig when no specialist implementation is required
    // for a collection.
    //
    // An ATN configuration is equal to another if both have the same state, they
    // predict the same alternative, and syntactic/semantic contexts are the same.
    public function 'equals(Collectable? o) returns boolean {
        match self.cType {
            lexerConfig => {
                return self.lEquals(o);
            }
            parserConfig => {
                return self.pEquals(o);
            }
            _ => {
                panic error("Invalid ATNConfig type");
            }
        }
    }

    // PEquals is the default comparison function for a Parser ATNConfig when no specialist implementation is required
    // for a collection.
    //
    // An ATN configuration is equal to another if both have the same state, they
    // predict the same alternative, and syntactic/semantic contexts are the same.
    public function pEquals(Collectable? o) returns boolean {
        // Go: var other, ok = o.(*ATNConfig); if !ok { return false }. Go's later
        // other == nil test (a typed nil pointer) is also covered here, by o is ().
        if o !is ATNConfig {
            return false;
        }
        ATNConfig other = o;
        if self === other {
            return true;
        }

        boolean equal;

        PredictionContext? context = self.context;
        if context is () {
            equal = other.context is ();
        } else {
            equal = context.'equals(other.context);
        }

        boolean nums = (<ATNState>self.state).getStateNumber() == (<ATNState>other.state).getStateNumber();
        boolean alts = self.alt == other.alt;
        boolean cons = (<SemanticContext>self.semanticContext).'equals(other.semanticContext);
        boolean sups = self.precedenceFilterSuppressed == other.precedenceFilterSuppressed;

        return nums && alts && cons && sups && equal;
    }

    // Hash is the default hash function for a parser ATNConfig, when no specialist hash function
    // is required for a collection
    public function hash() returns int {
        match self.cType {
            lexerConfig => {
                return self.lHash();
            }
            parserConfig => {
                return self.pHash();
            }
            _ => {
                panic error("Invalid ATNConfig type");
            }
        }
    }

    // PHash is the default hash function for a parser ATNConfig, when no specialist hash function
    // is required for a collection
    public function pHash() returns int {
        int c = 0;
        PredictionContext? context = self.context;
        if context !is () {
            c = context.hash();
        }

        int h = murmurInit(7);
        h = murmurUpdate(h, (<ATNState>self.state).getStateNumber());
        h = murmurUpdate(h, self.alt);
        h = murmurUpdate(h, c);
        h = murmurUpdate(h, (<SemanticContext>self.semanticContext).hash());
        return murmurFinish(h, 4);
    }

    // String returns a string representation of the ATNConfig, usually used for debugging purposes
    public function toString() returns string {
        string s1 = "";
        string s2 = "";
        string s3 = "";

        PredictionContext? context = self.context;
        if context !is () {
            s1 = ",[" + context.toString() + "]";
        }

        if self.semanticContext !== SemanticContextNone {
            s2 = "," + sprint(self.semanticContext);
        }

        if self.reachesIntoOuterContext > 0 {
            s3 = ",up=" + self.reachesIntoOuterContext.toString();
        }

        return "(" + sprint(self.state) + "," + self.alt.toString() + s1 + s2 + s3 + ")";
    }

    // LHash is the default hash function for Lexer ATNConfig objects, it can be used directly or via
    // the default comparator [ObjEqComparator].
    public function lHash() returns int {
        int f;
        if self.passedThroughNonGreedyDecision {
            f = 1;
        } else {
            f = 0;
        }
        int h = murmurInit(7);
        h = murmurUpdate(h, (<ATNState>self.state).getStateNumber());
        h = murmurUpdate(h, self.alt);
        h = murmurUpdate(h, (<PredictionContext>self.context).hash());
        h = murmurUpdate(h, (<SemanticContext>self.semanticContext).hash());
        h = murmurUpdate(h, f);
        // Q8: a nil executor hashes as 0, as Java's MurmurHash.update(hash, null) does;
        // Go's nil-receiver LexerActionExecutor.Hash returned 61 (lexer_action_executor.go:144-147).
        LexerActionExecutor? lexerActionExecutor = self.lexerActionExecutor;
        h = murmurUpdate(h, lexerActionExecutor is () ? 0 : lexerActionExecutor.hash());
        h = murmurFinish(h, 6);
        return h;
    }

    // LEquals is the default comparison function for Lexer ATNConfig objects, it can be used directly or via
    // the default comparator [ObjEqComparator].
    public function lEquals(Collectable? other) returns boolean {
        if other !is ATNConfig {
            return false;
        }
        ATNConfig otherT = other;
        if self === otherT {
            return true;
        } else if otherT.cType != lexerConfig {
            // K61: Java's LexerATNConfig.equals is false for a configuration that isn't a
            // LexerATNConfig; Go had no such test.
            return false;
        } else if self.passedThroughNonGreedyDecision != otherT.passedThroughNonGreedyDecision {
            return false;
        }

        LexerActionExecutor? lexerActionExecutor = self.lexerActionExecutor;
        LexerActionExecutor? otherExecutor = otherT.lexerActionExecutor;
        if lexerActionExecutor is () && otherExecutor is () {
            // K11: Java goes on to compare the rest of the configuration; Go returned true here.
        } else if lexerActionExecutor !is () && otherExecutor !is () {
            if !lexerActionExecutor.'equals(otherExecutor) {
                return false;
            }
        } else {
            return false; // One but not both, are nil
        }

        return self.pEquals(otherT);
    }
}

// NewATNConfig6 creates a new ATNConfig instance given a state, alt and context only
public function newATNConfig6(ATNState? state, int alt, PredictionContext? context) returns ATNConfig {
    return newATNConfig5(state, alt, context, SemanticContextNone);
}

// NewATNConfig5 creates a new ATNConfig instance given a state, alt, context and semantic context
public function newATNConfig5(ATNState? state, int alt, PredictionContext? context, SemanticContext? semanticContext) returns ATNConfig {
    if semanticContext is () {
        panic error("semanticContext cannot be nil"); // TODO: Necessary?
    }

    ATNConfig pac = new;
    pac.state = state;
    pac.alt = alt;
    pac.context = context;
    pac.semanticContext = semanticContext;
    pac.cType = parserConfig;
    return pac;
}

// NewATNConfig4 creates a new ATNConfig instance given an existing config, and a state only
public function newATNConfig4(ATNConfig c, ATNState? state) returns ATNConfig {
    return newATNConfig(c, state, c.getContext(), c.getSemanticContext());
}

// NewATNConfig3 creates a new ATNConfig instance given an existing config, a state and a semantic context
public function newATNConfig3(ATNConfig c, ATNState? state, SemanticContext? semanticContext) returns ATNConfig {
    return newATNConfig(c, state, c.getContext(), semanticContext);
}

// NewATNConfig2 creates a new ATNConfig instance given an existing config, and a context only
public function newATNConfig2(ATNConfig c, SemanticContext? semanticContext) returns ATNConfig {
    return newATNConfig(c, c.getState(), c.getContext(), semanticContext);
}

// NewATNConfig1 creates a new ATNConfig instance given an existing config, a state, and a context only
public function newATNConfig1(ATNConfig c, ATNState? state, PredictionContext? context) returns ATNConfig {
    return newATNConfig(c, state, context, c.getSemanticContext());
}

// NewATNConfig creates a new ATNConfig instance given an existing config, a state, a context and a semantic context, other 'constructors'
// are just wrappers around this one.
public function newATNConfig(ATNConfig c, ATNState? state, PredictionContext? context, SemanticContext? semanticContext) returns ATNConfig {
    ATNConfig b = new;
    b.initATNConfig(c, state, c.getAlt(), context, semanticContext);
    b.cType = parserConfig;
    return b;
}

public function newLexerATNConfig6(ATNState? state, int alt, PredictionContext? context) returns ATNConfig {
    ATNConfig lac = new;
    lac.state = state;
    lac.alt = alt;
    lac.context = context;
    lac.semanticContext = SemanticContextNone;
    lac.cType = lexerConfig;
    return lac;
}

public function newLexerATNConfig4(ATNConfig c, ATNState? state) returns ATNConfig {
    ATNConfig lac = new;
    lac.lexerActionExecutor = c.lexerActionExecutor;
    lac.passedThroughNonGreedyDecision = checkNonGreedyDecision(c, state);
    lac.initATNConfig(c, state, c.getAlt(), c.getContext(), c.getSemanticContext());
    lac.cType = lexerConfig;
    return lac;
}

public function newLexerATNConfig3(ATNConfig c, ATNState? state, LexerActionExecutor? lexerActionExecutor) returns ATNConfig {
    ATNConfig lac = new;
    lac.lexerActionExecutor = lexerActionExecutor;
    lac.passedThroughNonGreedyDecision = checkNonGreedyDecision(c, state);
    lac.initATNConfig(c, state, c.getAlt(), c.getContext(), c.getSemanticContext());
    lac.cType = lexerConfig;
    return lac;
}

public function newLexerATNConfig2(ATNConfig c, ATNState? state, PredictionContext? context) returns ATNConfig {
    ATNConfig lac = new;
    lac.lexerActionExecutor = c.lexerActionExecutor;
    lac.passedThroughNonGreedyDecision = checkNonGreedyDecision(c, state);
    lac.initATNConfig(c, state, c.getAlt(), context, c.getSemanticContext());
    lac.cType = lexerConfig;
    return lac;
}

//goland:noinspection GoUnusedExportedFunction
public function newLexerATNConfig1(ATNState? state, int alt, PredictionContext? context) returns ATNConfig {
    ATNConfig lac = new;
    lac.state = state;
    lac.alt = alt;
    lac.context = context;
    lac.semanticContext = SemanticContextNone;
    lac.cType = lexerConfig;
    return lac;
}

function checkNonGreedyDecision(ATNConfig 'source, ATNState? target) returns boolean {
    // Go: var ds, ok = target.(DecisionState)
    return 'source.passedThroughNonGreedyDecision || (target is DecisionState && target.getNonGreedy());
}
