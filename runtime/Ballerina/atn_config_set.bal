// Copyright (c) 2012-2022 The ANTLR Project. All rights reserved.
// Use of this file is governed by the BSD 3-clause license that
// can be found in the LICENSE.txt file in the project root.

// ATNConfigSet is a specialized set of ATNConfig that tracks information
// about its elements and can combine similar configurations using a
// graph-structured stack.
public class ATNConfigSet {
    // No *Collectable: ErrorListener's methods name this class (E40, section 3.2
    // exception); it is a Collectable by its members.

    int cachedHash = 0;

    // configLookup is used to determine whether two ATNConfigSets are equal. We
    // need all configurations with the same (s, i, _, semctx) to be equal. A key
    // effectively doubles the number of objects associated with ATNConfigs. All
    // keys are hashed by (s, i, _, pi), not including the context. Wiped out when
    // read-only because a set becomes a DFA state.
    JStore? configLookup = ();

    // configs is the added elements that did not match an existing key in configLookup
    // K66: never nil, as Java's list; Go's slice was nil until the first Add.
    ATNConfig[] configs = [];

    // TODO: These fields make me pretty uncomfortable, but it is nice to pack up
    // info together because it saves re-computation. Can we track conflicts as they
    // are added to save scanning configs later?
    BitSet? conflictingAlts = ();

    // dipsIntoOuterContext is used by parsers and lexers. In a lexer, it indicates
    // we hit a pred while computing a closure operation. Do not make a DFA state
    // from the ATNConfigSet in this case. TODO: How is this used by parsers?
    boolean dipsIntoOuterContext = false;

    // fullCtx is whether it is part of a full context LL prediction. Used to
    // determine how to merge $. It is a wildcard with SLL, but not for an LL
    // context merge.
    boolean fullCtx = false;

    // Used in parser and lexer. In lexer, it indicates we hit a pred
    // while computing a closure operation. Don't make a DFA state from this set.
    boolean hasSemanticContext = false;

    // readOnly is whether it is read-only. Do not
    // allow any code to manipulate the set if true because DFA states will point at
    // sets and those must not change. It not, protect other fields; conflictingAlts
    // in particular, which is assigned after readOnly.
    boolean readOnly = false;

    // TODO: These fields make me pretty uncomfortable, but it is nice to pack up
    // info together because it saves re-computation. Can we track conflicts as they
    // are added to save scanning configs later?
    int uniqueAlt = 0;

    // Alts returns the combined set of alts for all the configurations in this set.
    public function alts() returns BitSet {
        BitSet alts = newBitSet();
        foreach ATNConfig it in self.configs {
            alts.add(it.getAlt());
        }
        return alts;
    }

    // Add merges contexts with existing configs for (s, i, pi, _),
    // where 's' is the ATNConfig.state, 'i' is the ATNConfig.alt, and
    // 'pi' is the [ATNConfig].semanticContext.
    //
    // We use (s,i,pi) as the key.
    // Updates dipsIntoOuterContext and hasSemanticContext when necessary.
    public function add(ATNConfig config, JPCMap? mergeCache) returns boolean {
        if self.readOnly {
            panic error("This set is readonly"); // K67: Go said "set is read-only"
        }

        if config.getSemanticContext() !== SemanticContextNone {
            self.hasSemanticContext = true;
        }

        if config.getReachesIntoOuterContext() > 0 {
            self.dipsIntoOuterContext = true;
        }

        var [existing0, present] = (<JStore>self.configLookup).put(config);
        ATNConfig existing = <ATNConfig>existing0;

        // The config was not already in the set
        //
        if !present {
            self.cachedHash = -1;
            self.configs.push(config); // Track order here
            return true;
        }

        // Merge a previous (s, i, pi, _) with it and save the result
        boolean rootIsWildcard = !self.fullCtx;
        PredictionContext merged = merge(<PredictionContext>existing.getContext(), <PredictionContext>config.getContext(), rootIsWildcard, mergeCache);

        // No need to check for existing.context because config.context is in the cache,
        // since the only way to create new graphs is the "call rule" and here. We cache
        // at both places.
        existing.setReachesIntoOuterContext(intMax(existing.getReachesIntoOuterContext(), config.getReachesIntoOuterContext()));

        // Preserve the precedence filter suppression during the merge
        if config.getPrecedenceFilterSuppressed() {
            existing.setPrecedenceFilterSuppressed(true);
        }

        // Replace the context because there is no need to do alt mapping
        existing.setContext(merged);

        return true;
    }

    // GetStates returns the set of states represented by all configurations in this config set
    public function getStates() returns JStore {

        // states uses the standard comparator and Hash() provided by the ATNState instance
        //
        JStore states = newJStore(aStateEqInst, ATNStateCollection, "ATNConfigSet.GetStates()");

        foreach int i in 0 ..< self.configs.length() {
            _ = states.put(self.configs[i].getState());
        }

        return states;
    }

    public function getPredicates() returns SemanticContext?[] {
        SemanticContext?[] predicates = [];

        foreach int i in 0 ..< self.configs.length() {
            SemanticContext? c = self.configs[i].getSemanticContext();

            if c !== SemanticContextNone {
                predicates.push(c);
            }
        }

        return predicates;
    }

    public function optimizeConfigs(BaseATNSimulator interpreter) {
        if self.readOnly {
            panic error("This set is readonly"); // K67: Go said "set is read-only"
        }

        // Empty indicate no optimization is possible
        JStore? configLookup = self.configLookup;
        if configLookup is () || configLookup.len() == 0 {
            return;
        }

        foreach int i in 0 ..< self.configs.length() {
            ATNConfig config = self.configs[i];
            config.setContext(interpreter.getCachedContext(config.getContext()));
        }
    }

    public function addAll(ATNConfig[] coll) returns boolean {
        foreach int i in 0 ..< coll.length() {
            _ = self.add(coll[i], ());
        }

        return false;
    }

    // Compare The configs are only equal if they are in the same order and their Equals function returns true.
    // Java uses ArrayList.equals(), which requires the same order.
    public function compare(ATNConfigSet bs) returns boolean {
        if self.configs.length() != bs.configs.length() {
            return false;
        }
        foreach int i in 0 ..< self.configs.length() {
            if !self.configs[i].'equals(bs.configs[i]) {
                return false;
            }
        }

        return true;
    }

    public function 'equals(Collectable? other) returns boolean {
        if self === other {
            return true;
        } else if other !is ATNConfigSet {
            return false;
        }

        ATNConfigSet other2 = <ATNConfigSet>other;
        // K65: Java compares the two BitSets by identity. Go:
        // switch {
        // case b.conflictingAlts == nil && other2.conflictingAlts == nil:
        //     eca = true
        // case b.conflictingAlts != nil && other2.conflictingAlts != nil:
        //     eca = b.conflictingAlts.equals(other2.conflictingAlts)
        // }
        boolean eca = self.conflictingAlts === other2.conflictingAlts;
        // K66: Go's first term, b.configs != nil, is always true here.
        return self.fullCtx == other2.fullCtx &&
            self.uniqueAlt == other2.uniqueAlt &&
            eca &&
            self.hasSemanticContext == other2.hasSemanticContext &&
            self.dipsIntoOuterContext == other2.dipsIntoOuterContext &&
            self.compare(other2);
    }

    public function hash() returns int {
        if self.readOnly {
            if self.cachedHash == -1 {
                self.cachedHash = self.hashCodeConfigs();
            }

            return self.cachedHash;
        }

        return self.hashCodeConfigs();
    }

    function hashCodeConfigs() returns int {
        // K27: Java's 32-bit int arithmetic (Q8); Go computed 31*h + x in 64 bits.
        int h = 1;
        foreach ATNConfig config in self.configs {
            h = add32(mul32(31, h), config.hash());
        }
        return h;
    }

    public function contains(ATNConfig item) returns boolean {
        if self.readOnly {
            // K67: Go said "not implemented for read-only sets"
            panic error("This method is not implemented for readonly sets.");
        }
        JStore? configLookup = self.configLookup;
        if configLookup is () {
            return false;
        }
        return configLookup.contains(item);
    }

    public function containsFast(ATNConfig item) returns boolean {
        return self.contains(item);
    }

    public function clear() {
        if self.readOnly {
            panic error("This set is readonly"); // K67: Go said "set is read-only"
        }
        self.configs = [];
        self.cachedHash = -1;
        self.configLookup = newJStore(aConfCompInst, ATNConfigLookupCollection, "NewATNConfigSet()");
    }

    public function toString() returns string {

        string[] s = ["["];

        foreach int i in 0 ..< self.configs.length() {
            ATNConfig c = self.configs[i];
            s.push(c.toString());

            if i != self.configs.length() - 1 {
                s.push(", ");
            }
        }

        s.push("]");

        if self.hasSemanticContext {
            s.push(",hasSemanticContext=" + self.hasSemanticContext.toString());
        }

        if self.uniqueAlt != ATNInvalidAltNumber {
            s.push(",uniqueAlt=" + self.uniqueAlt.toString());
        }

        BitSet? conflictingAlts = self.conflictingAlts;
        if conflictingAlts !is () {
            s.push(",conflictingAlts=" + conflictingAlts.toString());
        }

        if self.dipsIntoOuterContext {
            s.push(",dipsIntoOuterContext");
        }

        return string:'join("", ...s);
    }
}

// NewATNConfigSet creates a new ATNConfigSet instance.
public function newATNConfigSet(boolean fullCtx) returns ATNConfigSet {
    ATNConfigSet s = new;
    s.cachedHash = -1;
    s.configLookup = newJStore(aConfCompInst, ATNConfigLookupCollection, "NewATNConfigSet()");
    s.fullCtx = fullCtx;
    return s;
}

// NewOrderedATNConfigSet creates a config set with a slightly different Hash/Equal pair
// for use in lexers.
public function newOrderedATNConfigSet() returns ATNConfigSet {
    ATNConfigSet s = new;
    s.cachedHash = -1;
    // This set uses the standard Hash() and Equals() from ATNConfig
    s.configLookup = newJStore(aConfEqInst, ATNConfigCollection, "ATNConfigSet.NewOrderedATNConfigSet()");
    s.fullCtx = false;
    return s;
}
