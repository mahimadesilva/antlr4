// Copyright (c) 2012-2022 The ANTLR Project. All rights reserved.
// Use of this file is governed by the BSD 3-clause license that
// can be found in the LICENSE.txt file in the project root.

// Collectable is an interface that a struct should implement if it is to be
// usable as a key in these collections.
public type Collectable object {
    public function hash() returns int;
    public function 'equals(Collectable? other) returns boolean;
};

public type Comparator object {
    public function hash1(any o) returns int;
    public function equals2(any o1, any o2) returns boolean;
};

public type CollectionSource int;

public class CollectionDescriptor {
    public string sybolicName = "";
    public string description = "";
}

public const CollectionSource UnknownCollection = 0;
public const CollectionSource ATNConfigLookupCollection = 1;
public const CollectionSource ATNStateCollection = 2;
public const CollectionSource DFAStateCollection = 3;
public const CollectionSource ATNConfigCollection = 4;
public const CollectionSource PredictionContextCollection = 5;
public const CollectionSource SemanticContextCollection = 6;
public const CollectionSource ClosureBusyCollection = 7;
public const CollectionSource PredictionVisitedCollection = 8;
public const CollectionSource MergeCacheCollection = 9;
public const CollectionSource PredictionContextCacheCollection = 10;
public const CollectionSource AltSetCollection = 11;
public const CollectionSource ReachSetCollection = 12;

public map<CollectionDescriptor> CollectionDescriptors = collectionDescriptorsLiteral();

function collectionDescriptorsLiteral() returns map<CollectionDescriptor> {
    map<CollectionDescriptor> m = {};
    do {
        CollectionDescriptor d = new;
        d.sybolicName = "UnknownCollection";
        d.description = "Unknown collection type. Only used if the target author thought it was an unimportant collection.";
        m[UnknownCollection.toString()] = d;
    }
    do {
        CollectionDescriptor d = new;
        d.sybolicName = "ATNConfigCollection";
        d.description = "ATNConfig collection. Used to store the ATNConfigs for a particular state in the ATN." +
            "For instance, it is used to store the results of the closure() operation in the ATN.";
        m[ATNConfigCollection.toString()] = d;
    }
    do {
        CollectionDescriptor d = new;
        d.sybolicName = "ATNConfigLookupCollection";
        d.description = "ATNConfigLookup collection. Used to store the ATNConfigs for a particular state in the ATN." +
            "This is used to prevent duplicating equivalent states in an ATNConfigurationSet.";
        m[ATNConfigLookupCollection.toString()] = d;
    }
    do {
        CollectionDescriptor d = new;
        d.sybolicName = "ATNStateCollection";
        d.description = "ATNState collection. This is used to store the states of the ATN.";
        m[ATNStateCollection.toString()] = d;
    }
    do {
        CollectionDescriptor d = new;
        d.sybolicName = "DFAStateCollection";
        d.description = "DFAState collection. This is used to store the states of the DFA.";
        m[DFAStateCollection.toString()] = d;
    }
    do {
        CollectionDescriptor d = new;
        d.sybolicName = "PredictionContextCollection";
        d.description = "PredictionContext collection. This is used to store the prediction contexts of the ATN and cache computes.";
        m[PredictionContextCollection.toString()] = d;
    }
    do {
        CollectionDescriptor d = new;
        d.sybolicName = "SemanticContextCollection";
        d.description = "SemanticContext collection. This is used to store the semantic contexts of the ATN.";
        m[SemanticContextCollection.toString()] = d;
    }
    do {
        CollectionDescriptor d = new;
        d.sybolicName = "ClosureBusyCollection";
        d.description = "ClosureBusy collection. This is used to check and prevent infinite recursion right recursive rules." +
            "It stores ATNConfigs that are currently being processed in the closure() operation.";
        m[ClosureBusyCollection.toString()] = d;
    }
    do {
        CollectionDescriptor d = new;
        d.sybolicName = "PredictionVisitedCollection";
        d.description = "A map that records whether we have visited a particular context when searching through cached entries.";
        m[PredictionVisitedCollection.toString()] = d;
    }
    do {
        CollectionDescriptor d = new;
        d.sybolicName = "MergeCacheCollection";
        d.description = "A map that records whether we have already merged two particular contexts and can save effort by not repeating it.";
        m[MergeCacheCollection.toString()] = d;
    }
    do {
        CollectionDescriptor d = new;
        d.sybolicName = "PredictionContextCacheCollection";
        d.description = "A map that records whether we have already created a particular context and can save effort by not computing it again.";
        m[PredictionContextCacheCollection.toString()] = d;
    }
    do {
        CollectionDescriptor d = new;
        d.sybolicName = "AltSetCollection";
        d.description = "Used to eliminate duplicate alternatives in an ATN config set.";
        m[AltSetCollection.toString()] = d;
    }
    do {
        CollectionDescriptor d = new;
        d.sybolicName = "ReachSetCollection";
        d.description = "Used as merge cache to prevent us needing to compute the merge of two states if we have already done it.";
        m[ReachSetCollection.toString()] = d;
    }
    return m;
}

// JStore implements a container that allows the use of a struct to calculate the key
// for a collection of values akin to map. This is not meant to be a full-blown HashMap but just
// serve the needs of the ANTLR Go runtime.
//
// For ease of porting the logic of the runtime from the master target (Java), this collection
// operates in a similar way to Java, in that it can use any struct that supplies a Hash() and Equals()
// function as the key. The values are stored in a standard go map which internally is a form of hashmap
// itself, the key for the go map is the hash supplied by the key object. The collection is able to deal with
// hash conflicts by using a simple slice of values associated with the hash code indexed bucket. That isn't
// particularly efficient, but it is simple, and it works. As this is specifically for the ANTLR runtime, and
// we understand the requirements, then this is fine - this is not a general purpose collection.
public class JStore {
    map<any[]> store = {};
    int len_ = 0;
    Comparator? comparator = ();

    // Put will store given value in the collection. Note that the key for storage is generated from
    // the value itself - this is specifically because that is what ANTLR needs - this would not be useful
    // as any kind of general collection.
    //
    // If the key has a hash conflict, then the value will be added to the slice of values associated with the
    // hash, unless the value is already in the slice, in which case the existing value is returned. Value equivalence is
    // tested by calling the equals() method on the key.
    //
    // # If the given value is already present in the store, then the existing value is returned as v and exists is set to true
    //
    // If the given value is not present in the store, then the value is added to the store and returned as v and exists is set to false.
    public function put(any value) returns [any, boolean] {

        int kh = (<Comparator>self.comparator).hash1(value);

        any[]? bucket = self.store[kh.toString()];
        foreach any v1 in bucket ?: [] {
            if (<Comparator>self.comparator).equals2(value, v1) {
                return [v1, true];
            }
        }
        if bucket is () {
            self.store[kh.toString()] = [value];
        } else {
            bucket.push(value);
        }

        self.len_ += 1;
        return [value, false];
    }

    // Get will return the value associated with the key - the type of the key is the same type as the value
    // which would not generally be useful, but this is a specific thing for ANTLR where the key is
    // generated using the object we are going to store.
    public function get(any key) returns [any, boolean] {
        int kh = (<Comparator>self.comparator).hash1(key);
        foreach any v in self.store[kh.toString()] ?: [] {
            if (<Comparator>self.comparator).equals2(key, v) {
                return [v, true];
            }
        }
        return [key, false];
    }

    // Contains returns true if the given key is present in the store
    public function contains(any key) returns boolean {
        var [_, present] = self.get(key);
        return present;
    }

    public function sortedSlice(function (any i, any j) returns boolean less) returns any[] {
        any[] vs = [];
        foreach any[] v in self.store {
            vs.push(...v);
        }
        sortSlice(vs, less);

        return vs;
    }

    public function each(function (any) returns boolean f) {
        foreach any[] e in self.store {
            foreach any v in e {
                _ = f(v);
            }
        }
    }

    public function len() returns int {
        return self.len_;
    }

    public function values() returns any[] {
        any[] vs = [];
        foreach any[] e in self.store {
            vs.push(...e);
        }
        return vs;
    }

    // remove deletes the stored value equal to the given one, if there is one. Go's JStore
    // has no removal; Java's SemanticContext.filterPrecedencePredicates removes elements
    // from the set it filters (K20). An emptied bucket is deleted, so that a value put
    // back later goes to the end of values() (review R-14to21-1).
    function remove(any value) {
        int kh = (<Comparator>self.comparator).hash1(value);
        any[] bucket = self.store[kh.toString()] ?: [];
        foreach int i in 0 ..< bucket.length() {
            if (<Comparator>self.comparator).equals2(value, bucket[i]) {
                _ = bucket.remove(i);
                if bucket.length() == 0 {
                    _ = self.store.removeIfHasKey(kh.toString());
                }
                self.len_ -= 1;
                return;
            }
        }
    }
}

public function newJStore(Comparator? comparator, CollectionSource cType, string desc) returns JStore {

    if comparator is () {
        panic error("comparator cannot be nil");
    }

    JStore s = new;
    s.store = {};
    s.comparator = comparator;
    return s;
}

class entry {
    any key = ();
    any val = ();
}

public class JMap {
    map<entry[]> store = {};
    int len_ = 0;
    Comparator? comparator = ();

    public function put(any key, any val) returns [any, boolean] {
        int kh = (<Comparator>self.comparator).hash1(key);

        entry[]? bucket = self.store[kh.toString()];
        foreach entry e in bucket ?: [] {
            if (<Comparator>self.comparator).equals2(e.key, key) {
                any old = e.val;
                e.val = val;
                return [old, true];
            }
        }
        entry e = new;
        e.key = key;
        e.val = val;
        if bucket is () {
            self.store[kh.toString()] = [e];
        } else {
            bucket.push(e);
        }
        self.len_ += 1;
        return [val, false];
    }

    public function values() returns any[] {
        any[] vs = [];
        foreach entry[] e in self.store {
            foreach entry v in e {
                vs.push(v.val);
            }
        }
        return vs;
    }

    public function get(any key) returns [any, boolean] {
        any none = ();
        int kh = (<Comparator>self.comparator).hash1(key);
        foreach entry e in self.store[kh.toString()] ?: [] {
            if (<Comparator>self.comparator).equals2(e.key, key) {
                return [e.val, true];
            }
        }
        return [none, false];
    }

    public function len() returns int {
        return self.len_;
    }

    public function delete(any key) {
        int kh = (<Comparator>self.comparator).hash1(key);
        entry[] bucket = self.store[kh.toString()] ?: [];
        foreach int i in 0 ..< bucket.length() {
            entry e = bucket[i];
            if (<Comparator>self.comparator).equals2(e.key, key) {
                _ = bucket.remove(i);
                if bucket.length() == 0 {
                    _ = self.store.removeIfHasKey(kh.toString());
                }
                self.len_ -= 1;
                return;
            }
        }
    }

    public function clear() {
        self.store = {};
        self.len_ = 0;
    }
}

public function newJMap(Comparator? comparator, CollectionSource cType, string desc) returns JMap {
    JMap m = new;
    m.store = {};
    m.comparator = comparator;
    return m;
}

public class JPCMap {
    JMap store = new;
    int size = 0;

    public function get(PredictionContext? k1, PredictionContext? k2) returns [PredictionContext?, boolean] {
        // Do we have a map stored by k1?
        //
        var [m2, present] = self.store.get(k1);
        if present {
            // We found a map of values corresponding to k1, so now we need to look up k2 in that map
            //
            var [v, ok] = (<JMap>m2).get(k2);
            return [<PredictionContext?>v, ok];
        }
        return [(), false];
    }

    public function put(PredictionContext? k1, PredictionContext? k2, PredictionContext? v) {

        // First does a map already exist for k1?
        //
        var [m2, present] = self.store.get(k1);
        if present {
            [_, present] = (<JMap>m2).put(k2, v);
            if !present {
                self.size += 1;
            }
        } else {
            // No map found for k1, so we create it, add in our value, then store is
            //
            m2 = newJMap(pContextEqInst, PredictionContextCacheCollection, "map entry");

            _ = (<JMap>m2).put(k2, v);
            _ = self.store.put(k1, m2);
            self.size += 1;
        }
    }
}

public function newJPCMap(CollectionSource cType, string desc) returns JPCMap {
    JPCMap m = new;
    m.store = newJMap(pContextEqInst, cType, desc);
    return m;
}

public class JPCMap2 {
    map<JPCEntry[]> store = {};
    int size = 0;

    public function get(PredictionContext k1, PredictionContext k2) returns [PredictionContext?, boolean] {

        int h = dHash(k1, k2);
        foreach JPCEntry e in self.store[h.toString()] ?: [] {
            if (<PredictionContext>e.k1).'equals(k1) && (<PredictionContext>e.k2).'equals(k2) {
                return [e.v, true];
            }
        }
        return [(), false];
    }

    public function put(PredictionContext k1, PredictionContext k2, PredictionContext? v) returns [PredictionContext?, boolean] {
        int h = dHash(k1, k2);
        JPCEntry[]? bucket = self.store[h.toString()];
        foreach JPCEntry e in bucket ?: [] {
            if (<PredictionContext>e.k1).'equals(k1) && (<PredictionContext>e.k2).'equals(k2) {
                return [e.v, true];
            }
        }
        JPCEntry e = new;
        e.k1 = k1;
        e.k2 = k2;
        e.v = v;
        if bucket is () {
            self.store[h.toString()] = [e];
        } else {
            bucket.push(e);
        }
        self.size += 1;
        return [(), false];
    }
}

public class JPCEntry {
    PredictionContext? k1 = ();
    PredictionContext? k2 = ();
    PredictionContext? v = ();
}

public function newJPCMap2(CollectionSource cType, string desc) returns JPCMap2 {
    JPCMap2 m = new;
    m.store = {};
    return m;
}

function dHash(PredictionContext k1, PredictionContext k2) returns int {
    return k1.cachedHash * 31 + k2.cachedHash;
}

public class VisitEntry {
    PredictionContext? k = ();
    PredictionContext? v = ();
}

public class VisitRecord {
    map<PredictionContext?> store = {};
    int len = 0;

    public function release() {
        self.len = 0;
        self.store = {};
        lock {
            visitListPool.cache.push(self);
        }
    }

    public function get(PredictionContext k) returns [PredictionContext?, boolean] {
        PredictionContext? v = self.store[k.id.toString()];
        if v !is () {
            return [v, true];
        }
        return [(), false];
    }

    public function put(PredictionContext k, PredictionContext? v) returns [PredictionContext?, boolean] {
        self.store[k.id.toString()] = v;
        self.len += 1;
        return [v, false];
    }
}

public class VisitList {
    VisitRecord[] cache = [];
}

VisitList visitListPool = visitListPoolLiteral();

function visitListPoolLiteral() returns VisitList {
    VisitList v = new;
    v.cache = [];
    return v;
}

// NewVisitRecord returns a new VisitRecord instance from the pool if available.
// Note that this "map" uses a pointer as a key because we are emulating the behavior of
// IdentityHashMap in Java, which uses the `==` operator to compare whether the keys are equal,
// which means is the key the same reference to an object rather than is it .equals() to another
// object.
public function newVisitRecord() returns VisitRecord {
    VisitRecord vr;
    lock {
        if visitListPool.cache.length() == 0 {
            vr = new;
            vr.store = {};
        } else {
            vr = visitListPool.cache.shift();
            vr.store = {};
        }
    }
    return vr;
}
