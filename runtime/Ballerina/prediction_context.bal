// Copyright (c) 2012-2022 The ANTLR Project. All rights reserved.
// Use of this file is governed by the BSD 3-clause license that
// can be found in the LICENSE.txt file in the project root.

import ballerina/io;

// K10: Go sets this in func init(), which runs after BasePredictionContextEMPTY's initializer,
// so Go's empty hash is 0. As the variable's own initializer it is computed first (E43),
// giving Java's value.
int _emptyPredictionContextHash = murmurFinish(murmurInit(1), 0);

// func init() {
//     _emptyPredictionContextHash = murmurInit(1)
//     _emptyPredictionContextHash = murmurFinish(_emptyPredictionContextHash, 0)
// }

function calculateEmptyHash() returns int {
    return _emptyPredictionContextHash;
}

// BasePredictionContextEmptyReturnState represents {@code $} in an array in full context mode, $
// doesn't mean wildcard:
//
//   $ + x = [$,x]
//
// Here,
//
//   $ = EmptyReturnState
public const int BasePredictionContextEmptyReturnState = 0x7FFFFFFF;

// TODO: JI These are meant to be atomics - this does not seem to match the Java runtime here
//
//goland:noinspection GoUnusedGlobalVariable
public int BasePredictionContextglobalNodeCount = 1;
public int BasePredictionContextid = BasePredictionContextglobalNodeCount;

// predictionContextNextId numbers the contexts, as Java's globalNodeCount does, for the
// identity map in VisitRecord (jcollect.bal); Go keys that map by pointer.
int predictionContextNextId = 0;

function nextPredictionContextId() returns int {
    lock {
        int id = predictionContextNextId;
        predictionContextNextId += 1;
        return id;
    }
}

public const int PredictionContextEmpty = 0;
public const int PredictionContextSingleton = 1;
public const int PredictionContextArray = 2;

// PredictionContext is a go idiomatic implementation of PredictionContext that does not rty to
// emulate inheritance from Java, and can be used without an interface definition. An interface
// is not required because no user code will ever need to implement this interface.
public class PredictionContext {
    *Collectable;

    int cachedHash = 0;
    int pcType = 0;
    PredictionContext? parentCtx = ();
    int returnState = 0;
    PredictionContext?[] parents = [];
    int[] returnStates = [];
    int id = 0;

    public function hash() returns int {
        return self.cachedHash;
    }

    public function 'equals(Collectable? other) returns boolean {
        if self === other {
            return true;
        }
        match self.pcType {
            PredictionContextEmpty => {
                // K59: Java's EmptyPredictionContext equals only itself. Go:
                // otherP := other.(*PredictionContext)
                // return other == nil || otherP == nil || otherP.isEmpty()
                return false;
            }
            PredictionContextSingleton => {
                return self.singletonEquals(other);
            }
            PredictionContextArray => {
                return self.arrayEquals(other);
            }
        }
        return false;
    }

    public function arrayEquals(Collectable? o) returns boolean {
        if o is () {
            return false;
        }
        // Go also tests other == nil, a typed nil pointer, which is o is () here.
        PredictionContext other = <PredictionContext>o;
        if other.pcType != PredictionContextArray {
            return false;
        }
        if self.cachedHash != other.hash() {
            return false; // can't be same if hash is different
        }

        // Must compare the actual array elements and not just the array address
        //
        return intSlicesEqual(self.returnStates, other.returnStates) &&
            pcSliceEqual(self.parents, other.parents);
    }

    public function singletonEquals(Collectable? other) returns boolean {
        if other is () {
            return false;
        }
        // Go also tests otherP == nil, a typed nil pointer, which is other is () here.
        PredictionContext otherP = <PredictionContext>other;
        if otherP.pcType != PredictionContextSingleton {
            return false;
        }

        if self.cachedHash != otherP.hash() {
            return false; // Can't be same if hash is different
        }

        if self.returnState != otherP.getReturnState(0) {
            return false;
        }

        // Both parents must be nil if one is
        PredictionContext? parentCtx = self.parentCtx;
        if parentCtx is () {
            return otherP.parentCtx is ();
        }

        return parentCtx.'equals(otherP.parentCtx);
    }

    public function getParent(int i) returns PredictionContext? {
        match self.pcType {
            PredictionContextEmpty => {
                return ();
            }
            PredictionContextSingleton => {
                return self.parentCtx;
            }
            PredictionContextArray => {
                return self.parents[i];
            }
        }
        return ();
    }

    function getReturnState(int i) returns int {
        match self.pcType {
            PredictionContextArray => {
                return self.returnStates[i];
            }
            _ => {
                return self.returnState;
            }
        }
    }

    public function getReturnStates() returns int[] {
        match self.pcType {
            PredictionContextArray => {
                return self.returnStates;
            }
            _ => {
                return [self.returnState];
            }
        }
    }

    function length() returns int {
        match self.pcType {
            PredictionContextArray => {
                return self.returnStates.length();
            }
            _ => {
                return 1;
            }
        }
    }

    function hasEmptyPath() returns boolean {
        match self.pcType {
            PredictionContextSingleton => {
                return self.returnState == BasePredictionContextEmptyReturnState;
            }
        }
        return self.getReturnState(self.length() - 1) == BasePredictionContextEmptyReturnState;
    }

    public function toString() returns string {
        match self.pcType {
            PredictionContextEmpty => {
                return "$";
            }
            PredictionContextSingleton => {
                string up;

                PredictionContext? parentCtx = self.parentCtx;
                if parentCtx is () {
                    up = "";
                } else {
                    up = parentCtx.toString();
                }

                if up.length() == 0 {
                    if self.returnState == BasePredictionContextEmptyReturnState {
                        return "$";
                    }

                    return self.returnState.toString();
                }

                return self.returnState.toString() + " " + up;
            }
            PredictionContextArray => {
                if self.isEmpty() {
                    return "[]";
                }

                string[] s = ["["];
                foreach int i in 0 ..< self.returnStates.length() {
                    if i > 0 {
                        s.push(", ");
                    }
                    if self.returnStates[i] == BasePredictionContextEmptyReturnState {
                        s.push("$");
                        continue;
                    }
                    s.push(self.returnStates[i].toString());
                    // K25: Java tests for a null parent and prints the parent after a space;
                    // Go tested !p.parents[i].isEmpty() and printed "nil" for $.
                    PredictionContext? parent = self.parents[i];
                    if parent !is () {
                        s.push(" " + parent.toString());
                    } else {
                        s.push("null");
                    }
                }
                s.push("]");
                return string:'join("", ...s);
            }
            _ => {
                return "unknown";
            }
        }
    }

    function isEmpty() returns boolean {
        match self.pcType {
            PredictionContextEmpty => {
                return true;
            }
            PredictionContextArray => {
                // since EmptyReturnState can only appear in the last position, we
                // don't need to verify that size==1
                return self.returnStates[0] == BasePredictionContextEmptyReturnState;
            }
            _ => {
                return false;
            }
        }
    }

    public function 'type() returns int {
        return self.pcType;
    }
}

public function newEmptyPredictionContext() returns PredictionContext {
    PredictionContext nep = new;
    nep.id = nextPredictionContextId();
    nep.cachedHash = calculateEmptyHash();
    nep.pcType = PredictionContextEmpty;
    nep.returnState = BasePredictionContextEmptyReturnState;
    return nep;
}

public function newBaseSingletonPredictionContext(PredictionContext? parent, int returnState) returns PredictionContext {
    PredictionContext pc = new;
    pc.id = nextPredictionContextId();
    pc.pcType = PredictionContextSingleton;
    pc.returnState = returnState;
    pc.parentCtx = parent;
    if parent !is () {
        pc.cachedHash = calculateHash(parent, returnState);
    } else {
        pc.cachedHash = calculateEmptyHash();
    }
    return pc;
}

public function singletonBasePredictionContextCreate(PredictionContext? parent, int returnState) returns PredictionContext {
    if returnState == BasePredictionContextEmptyReturnState && parent is () {
        // someone can pass in the bits of an array ctx that mean $
        return BasePredictionContextEMPTY;
    }
    return newBaseSingletonPredictionContext(parent, returnState);
}

public function newArrayPredictionContext(PredictionContext?[] parents, int[] returnStates) returns PredictionContext {
    // Parent can be nil only if full ctx mode and we make an array
    // from {@link //EMPTY} and non-empty. We merge {@link //EMPTY} by using
    // nil parent and
    // returnState == {@link //EmptyReturnState}.
    int hash = murmurInit(1);
    foreach PredictionContext? parent in parents {
        // K58: a nil parent hashes as 0, as in Java's MurmurHash.update(hash, null);
        // Go called parent.Hash() on it.
        hash = murmurUpdate(hash, parent is () ? 0 : parent.hash());
    }
    foreach int returnState in returnStates {
        hash = murmurUpdate(hash, returnState);
    }
    hash = murmurFinish(hash, parents.length() << 1);

    PredictionContext nec = new;
    nec.id = nextPredictionContextId();
    nec.cachedHash = hash;
    nec.pcType = PredictionContextArray;
    nec.parents = parents;
    nec.returnStates = returnStates;
    return nec;
}

function calculateHash(PredictionContext parent, int returnState) returns int {
    int h = murmurInit(1);
    h = murmurUpdate(h, parent.hash());
    h = murmurUpdate(h, returnState);
    return murmurFinish(h, 2);
}

// Convert a {@link RuleContext} tree to a {@link BasePredictionContext} graph.
// Return {@link //EMPTY} if {@code outerContext} is empty or nil.
// /
function predictionContextFromRuleContext(ATN a, RuleContext? outerContext0) returns PredictionContext {
    // Go: if outerContext == nil { outerContext = ParserRuleContextEmpty } (E44)
    RuleContext outerContext = outerContext0 is () ? ParserRuleContextEmpty : outerContext0;
    // if we are in RuleContext of start rule, s, then BasePredictionContext
    // is EMPTY. Nobody called us. (if we are empty, return empty)
    if outerContext.getParent() is () || outerContext === ParserRuleContextEmpty {
        return BasePredictionContextEMPTY;
    }
    // If we have a parent, convert it to a BasePredictionContext graph
    PredictionContext parent = predictionContextFromRuleContext(a, <RuleContext>outerContext.getParent());
    ATNState state = <ATNState>a.states[outerContext.getInvokingState()];
    Transition transition = state.getTransitions()[0];

    return singletonBasePredictionContextCreate(parent, (<ATNState>(<RuleTransition>transition).followState).getStateNumber());
}

function merge(PredictionContext a, PredictionContext b, boolean rootIsWildcard, JPCMap? mergeCache) returns PredictionContext {

    // Share same graph if both same
    //
    if a === b || a.'equals(b) {
        return a;
    }

    // K58: Java's EmptyPredictionContext is a SingletonPredictionContext, so $ goes to
    // mergeSingletons too; Go tested only for PredictionContextSingleton.
    if (a.pcType == PredictionContextSingleton || a.pcType == PredictionContextEmpty) &&
            (b.pcType == PredictionContextSingleton || b.pcType == PredictionContextEmpty) {
        return mergeSingletons(a, b, rootIsWildcard, mergeCache);
    }
    // At least one of a or b is array
    // If one is $ and rootIsWildcard, return $ as wildcard
    if rootIsWildcard {
        if a.isEmpty() {
            return a;
        }
        if b.isEmpty() {
            return b;
        }
    }

    // Convert either Singleton or Empty to arrays, so that we can merge them
    //
    PredictionContext ara = convertToArray(a);
    PredictionContext arb = convertToArray(b);
    return mergeArrays(ara, arb, rootIsWildcard, mergeCache);
}

function convertToArray(PredictionContext pc) returns PredictionContext {
    match pc.'type() {
        PredictionContextEmpty => {
            // K58: Java converts $ like any singleton, to [$] with a nil parent; Go made
            // an array with no elements:
            // return NewArrayPredictionContext([]*PredictionContext{}, []int{})
            return newArrayPredictionContext([pc.getParent(0)], [pc.getReturnState(0)]);
        }
        PredictionContextSingleton => {
            return newArrayPredictionContext([pc.getParent(0)], [pc.getReturnState(0)]);
        }
        _ => {
            // Already an array
        }
    }
    return pc;
}

// mergeSingletons merges two Singleton [PredictionContext] instances.
//
// Stack tops equal, parents merge is same return left graph.
// <embed src="images/SingletonMerge_SameRootSamePar.svg"
// type="image/svg+xml"/></p>
//
// <p>Same stack top, parents differ merge parents giving array node, then
// remainders of those graphs. A new root node is created to point to the
// merged parents.<br>
// <embed src="images/SingletonMerge_SameRootDiffPar.svg"
// type="image/svg+xml"/></p>
//
// <p>Different stack tops pointing to same parent. Make array node for the
// root where both element in the root point to the same (original)
// parent.<br>
// <embed src="images/SingletonMerge_DiffRootSamePar.svg"
// type="image/svg+xml"/></p>
//
// <p>Different stack tops pointing to different parents. Make array node for
// the root where each element points to the corresponding original
// parent.<br>
// <embed src="images/SingletonMerge_DiffRootDiffPar.svg"
// type="image/svg+xml"/></p>
//
// @param a the first {@link SingletonBasePredictionContext}
// @param b the second {@link SingletonBasePredictionContext}
// @param rootIsWildcard {@code true} if this is a local-context merge,
// otherwise false to indicate a full-context merge
// @param mergeCache
// /
function mergeSingletons(PredictionContext a, PredictionContext b, boolean rootIsWildcard, JPCMap? mergeCache) returns PredictionContext {
    if mergeCache !is () {
        var [previous, present] = mergeCache.get(a, b);
        if present {
            return <PredictionContext>previous;
        }
        [previous, present] = mergeCache.get(b, a);
        if present {
            return <PredictionContext>previous;
        }
    }

    PredictionContext? rootMerge = mergeRoot(a, b, rootIsWildcard);
    if rootMerge !is () {
        if mergeCache !is () {
            mergeCache.put(a, b, rootMerge);
        }
        return rootMerge;
    }
    if a.returnState == b.returnState {
        PredictionContext parent = merge(<PredictionContext>a.parentCtx, <PredictionContext>b.parentCtx, rootIsWildcard, mergeCache);
        // if parent is same as existing a or b parent or reduced to a parent,
        // return it
        if parent.'equals(a.parentCtx) {
            return a; // ax + bx = ax, if a=b
        }
        if parent.'equals(b.parentCtx) {
            return b; // ax + bx = bx, if a=b
        }
        // else: ax + ay = a'[x,y]
        // merge parents x and y, giving array node with x,y then remainders
        // of those graphs. dup a, a' points at merged array.
        // New joined parent so create a new singleton pointing to it, a'
        PredictionContext spc = singletonBasePredictionContextCreate(parent, a.returnState);
        if mergeCache !is () {
            mergeCache.put(a, b, spc);
        }
        return spc;
    }
    // a != b payloads differ
    // see if we can collapse parents due to $+x parents if local ctx
    PredictionContext? singleParent = ();
    PredictionContext? aParentCtx = a.parentCtx;
    if a.'equals(b) || (aParentCtx !is () && aParentCtx.'equals(b.parentCtx)) { // ax +
        // bx =
        // [a,b]x
        singleParent = a.parentCtx;
    }
    if singleParent !is () { // parents are same
        // sort payloads and use same parent
        int[] payloads = [a.returnState, b.returnState];
        if a.returnState > b.returnState {
            payloads[0] = b.returnState;
            payloads[1] = a.returnState;
        }
        PredictionContext?[] parents = [singleParent, singleParent];
        PredictionContext apc = newArrayPredictionContext(parents, payloads);
        if mergeCache !is () {
            mergeCache.put(a, b, apc);
        }
        return apc;
    }
    // parents differ and can't merge them. Just pack together
    // into array can't merge.
    // ax + by = [ax,by]
    int[] payloads = [a.returnState, b.returnState];
    PredictionContext?[] parents = [a.parentCtx, b.parentCtx];
    if a.returnState > b.returnState { // sort by payload
        payloads[0] = b.returnState;
        payloads[1] = a.returnState;
        parents = [b.parentCtx, a.parentCtx];
    }
    PredictionContext apc = newArrayPredictionContext(parents, payloads);
    if mergeCache !is () {
        mergeCache.put(a, b, apc);
    }
    return apc;
}

// Handle case where at least one of {@code a} or {@code b} is
// {@link //EMPTY}. In the following diagrams, the symbol {@code $} is used
// to represent {@link //EMPTY}.
//
// <h2>Local-Context Merges</h2>
//
// <p>These local-context merge operations are used when {@code rootIsWildcard}
// is true.</p>
//
// <p>{@link //EMPTY} is superset of any graph return {@link //EMPTY}.<br>
// <embed src="images/LocalMerge_EmptyRoot.svg" type="image/svg+xml"/></p>
//
// <p>{@link //EMPTY} and anything is {@code //EMPTY}, so merged parent is
// {@code //EMPTY} return left graph.<br>
// <embed src="images/LocalMerge_EmptyParent.svg" type="image/svg+xml"/></p>
//
// <p>Special case of last merge if local context.<br>
// <embed src="images/LocalMerge_DiffRoots.svg" type="image/svg+xml"/></p>
//
// <h2>Full-Context Merges</h2>
//
// <p>These full-context merge operations are used when {@code rootIsWildcard}
// is false.</p>
//
// <p><embed src="images/FullMerge_EmptyRoots.svg" type="image/svg+xml"/></p>
//
// <p>Must keep all contexts {@link //EMPTY} in array is a special value (and
// nil parent).<br>
// <embed src="images/FullMerge_EmptyRoot.svg" type="image/svg+xml"/></p>
//
// <p><embed src="images/FullMerge_SameRoot.svg" type="image/svg+xml"/></p>
//
// @param a the first {@link SingletonBasePredictionContext}
// @param b the second {@link SingletonBasePredictionContext}
// @param rootIsWildcard {@code true} if this is a local-context merge,
// otherwise false to indicate a full-context merge
// /
function mergeRoot(PredictionContext a, PredictionContext b, boolean rootIsWildcard) returns PredictionContext? {
    if rootIsWildcard {
        if a.pcType == PredictionContextEmpty {
            return BasePredictionContextEMPTY; // // + b =//
        }
        if b.pcType == PredictionContextEmpty {
            return BasePredictionContextEMPTY; // a +// =//
        }
    } else {
        if a.isEmpty() && b.isEmpty() {
            return BasePredictionContextEMPTY; // $ + $ = $
        } else if a.isEmpty() { // $ + x = [$,x]
            int[] payloads = [b.getReturnState(-1), BasePredictionContextEmptyReturnState];
            PredictionContext?[] parents = [b.getParent(-1), ()];
            return newArrayPredictionContext(parents, payloads);
        } else if b.isEmpty() { // x + $ = [$,x] ($ is always first if present)
            int[] payloads = [a.getReturnState(-1), BasePredictionContextEmptyReturnState];
            PredictionContext?[] parents = [a.getParent(-1), ()];
            return newArrayPredictionContext(parents, payloads);
        }
    }
    return ();
}

// Merge two {@link ArrayBasePredictionContext} instances.
//
// <p>Different tops, different parents.<br>
// <embed src="images/ArrayMerge_DiffTopDiffPar.svg" type="image/svg+xml"/></p>
//
// <p>Shared top, same parents.<br>
// <embed src="images/ArrayMerge_ShareTopSamePar.svg" type="image/svg+xml"/></p>
//
// <p>Shared top, different parents.<br>
// <embed src="images/ArrayMerge_ShareTopDiffPar.svg" type="image/svg+xml"/></p>
//
// <p>Shared top, all shared parents.<br>
// <embed src="images/ArrayMerge_ShareTopSharePar.svg"
// type="image/svg+xml"/></p>
//
// <p>Equal tops, merge parents and reduce top to
// {@link SingletonBasePredictionContext}.<br>
// <embed src="images/ArrayMerge_EqualTop.svg" type="image/svg+xml"/></p>
//
//goland:noinspection GoBoolExpressions
function mergeArrays(PredictionContext a, PredictionContext b, boolean rootIsWildcard, JPCMap? mergeCache) returns PredictionContext {
    if mergeCache !is () {
        var [previous, present] = mergeCache.get(a, b);
        if present {
            if runtimeConfig.parserATNSimulatorTraceATNSim {
                io:println("mergeArrays a=" + a.toString() + ",b=" + b.toString() + " -> previous");
            }
            return <PredictionContext>previous;
        }
        [previous, present] = mergeCache.get(b, a);
        if present {
            if runtimeConfig.parserATNSimulatorTraceATNSim {
                io:println("mergeArrays a=" + a.toString() + ",b=" + b.toString() + " -> previous");
            }
            return <PredictionContext>previous;
        }
    }
    // merge sorted payloads a + b => M
    int i = 0; // walks a
    int j = 0; // walks b
    int k = 0; // walks target M array

    int[] mergedReturnStates = [];
    mergedReturnStates.setLength(a.returnStates.length() + b.returnStates.length());
    PredictionContext?[] mergedParents = [];
    mergedParents.setLength(a.returnStates.length() + b.returnStates.length());
    // walk and merge to yield mergedParents, mergedReturnStates
    while i < a.returnStates.length() && j < b.returnStates.length() {
        PredictionContext? aParent = a.parents[i];
        PredictionContext? bParent = b.parents[j];
        if a.returnStates[i] == b.returnStates[j] {
            // same payload (stack tops are equal), must yield merged singleton
            int payload = a.returnStates[i];
            // $+$ = $
            boolean bothDollars = payload == BasePredictionContextEmptyReturnState && aParent is () && bParent is ();
            boolean axAX = aParent !is () && bParent !is () && aParent.'equals(bParent); // ax+ax
            // ->
            // ax
            if bothDollars || axAX {
                mergedParents[k] = aParent; // choose left
                mergedReturnStates[k] = payload;
            } else { // ax+ay -> a'[x,y]
                PredictionContext mergedParent = merge(<PredictionContext>aParent, <PredictionContext>bParent, rootIsWildcard, mergeCache);
                mergedParents[k] = mergedParent;
                mergedReturnStates[k] = payload;
            }
            i += 1; // hop over left one as usual
            j += 1; // but also Skip one in right side since we merge
        } else if a.returnStates[i] < b.returnStates[j] { // copy a[i] to M
            mergedParents[k] = aParent;
            mergedReturnStates[k] = a.returnStates[i];
            i += 1;
        } else { // b > a, copy b[j] to M
            mergedParents[k] = bParent;
            mergedReturnStates[k] = b.returnStates[j];
            j += 1;
        }
        k += 1;
    }
    // copy over any payloads remaining in either array
    if i < a.returnStates.length() {
        foreach int p in i ..< a.returnStates.length() {
            mergedParents[k] = a.parents[p];
            mergedReturnStates[k] = a.returnStates[p];
            k += 1;
        }
    } else {
        foreach int p in j ..< b.returnStates.length() {
            mergedParents[k] = b.parents[p];
            mergedReturnStates[k] = b.returnStates[p];
            k += 1;
        }
    }
    // trim merged if we combined a few that had same stack tops
    if k < mergedParents.length() { // write index < last position trim
        if k == 1 { // for just one merged element, return singleton top
            PredictionContext pc = singletonBasePredictionContextCreate(mergedParents[0], mergedReturnStates[0]);
            if mergeCache !is () {
                mergeCache.put(a, b, pc);
            }
            return pc;
        }
        mergedParents = mergedParents.slice(0, k);
        mergedReturnStates = mergedReturnStates.slice(0, k);
    }

    PredictionContext M = newArrayPredictionContext(mergedParents, mergedReturnStates);

    // if we created same array as a or b, return that instead
    // TODO: JI track whether this is possible above during merge sort for speed and possibly avoid an allocation
    if M.'equals(a) {
        if mergeCache !is () {
            mergeCache.put(a, b, a);
        }
        if runtimeConfig.parserATNSimulatorTraceATNSim {
            io:println("mergeArrays a=" + a.toString() + ",b=" + b.toString() + " -> a");
        }
        return a;
    }
    if M.'equals(b) {
        if mergeCache !is () {
            mergeCache.put(a, b, b);
        }
        if runtimeConfig.parserATNSimulatorTraceATNSim {
            io:println("mergeArrays a=" + a.toString() + ",b=" + b.toString() + " -> b");
        }
        return b;
    }
    combineCommonParents(mergedParents);

    if mergeCache !is () {
        mergeCache.put(a, b, M);
    }
    if runtimeConfig.parserATNSimulatorTraceATNSim {
        io:println("mergeArrays a=" + a.toString() + ",b=" + b.toString() + " -> " + M.toString());
    }
    return M;
}

// Make pass over all M parents and merge any Equals() ones.
// Note that we pass a pointer to the slice as we want to modify it in place.
//
//goland:noinspection GoUnusedFunction
function combineCommonParents(PredictionContext?[] parents) {
    JStore uniqueParents = newJStore(pContextEqInst, PredictionContextCollection, "combineCommonParents for PredictionContext");

    foreach int p in 0 ..< parents.length() {
        PredictionContext? parent = parents[p];
        // K58: a nil parent (the $ entry) stays nil, as Java's HashMap maps null to
        // null; JStore can't hold nil.
        if parent !is () {
            _ = uniqueParents.put(parent);
        }
    }
    foreach int q in 0 ..< parents.length() {
        PredictionContext? parent = parents[q];
        if parent !is () {
            var [pc, _] = uniqueParents.get(parent);
            parents[q] = <PredictionContext>pc;
        }
    }
}

function getCachedBasePredictionContext(PredictionContext context, PredictionContextCache contextCache, VisitRecord visited) returns PredictionContext {
    if context.isEmpty() {
        return context;
    }
    var [existing, present] = visited.get(context);
    if present {
        return <PredictionContext>existing;
    }

    [existing, present] = contextCache.get(context);
    if present {
        _ = visited.put(context, existing);
        return <PredictionContext>existing;
    }
    boolean changed = false;
    PredictionContext?[] parents = [];
    parents.setLength(context.length());
    foreach int i in 0 ..< parents.length() {
        PredictionContext parent = getCachedBasePredictionContext(<PredictionContext>context.getParent(i), contextCache, visited);
        if changed || !parent.'equals(context.getParent(i)) {
            if !changed {
                parents = [];
                parents.setLength(context.length());
                foreach int j in 0 ..< context.length() {
                    parents[j] = context.getParent(j);
                }
                changed = true;
            }
            parents[i] = parent;
        }
    }
    if !changed {
        _ = contextCache.add(context);
        _ = visited.put(context, context);
        return context;
    }
    PredictionContext updated;
    if parents.length() == 0 {
        updated = BasePredictionContextEMPTY;
    } else if parents.length() == 1 {
        updated = singletonBasePredictionContextCreate(parents[0], context.getReturnState(0));
    } else {
        updated = newArrayPredictionContext(parents, context.getReturnStates());
    }
    _ = contextCache.add(updated);
    _ = visited.put(updated, updated);
    _ = visited.put(context, updated);

    return updated;
}
