// Tests that JMap behaves as Java's HashMap does, including K27's overwrite and clear
// (PORTING.md D66), and that JStore and VisitRecord keep Java's set and identity-map
// semantics. Keys collide on purpose (hash = v % 4). The expected values were printed by
// Java's HashMap and Array2DHashSet (experiments/ref/CollCheck.java, 2026-12-03).

import ballerina/test;

class CollKey {
    int v;
    string tag;

    function init(int v, string tag) {
        self.v = v;
        self.tag = tag;
    }
}

class CollKeyComparator {
    *Comparator;

    public function hash1(any o) returns int => (<CollKey>o).v % 4;
    public function equals2(any o1, any o2) returns boolean => (<CollKey>o1).v == (<CollKey>o2).v;
}

function collTag(any k) returns string {
    CollKey c = <CollKey>k;
    return c.v.toString() + c.tag;
}

@test:Config {}
function jmapMatchesJavaHashMap() {
    JMap m = newJMap(new CollKeyComparator(), UnknownCollection, "test");
    var [_, p1] = m.put(new CollKey(1, "a"), "one");
    test:assertFalse(p1);
    var [_, p5] = m.put(new CollKey(5, "a"), "five");
    test:assertFalse(p5);
    var [old, again] = m.put(new CollKey(1, "b"), "uno");
    test:assertTrue(again);
    test:assertEquals(old, "one");
    var [v1, ok1] = m.get(new CollKey(1, "c"));
    test:assertTrue(ok1);
    test:assertEquals(v1, "uno");
    test:assertEquals(m.len(), 2);
    var [v9, ok9] = m.get(new CollKey(9, "a"));
    test:assertFalse(ok9);
    test:assertTrue(v9 is ());
    m.delete(new CollKey(1, "d"));
    test:assertEquals(m.len(), 1);
    var [v5, ok5] = m.get(new CollKey(5, "e"));
    test:assertTrue(ok5);
    test:assertEquals(v5, "five");
    m.clear();
    test:assertEquals(m.len(), 0);
    var [_, okc] = m.get(new CollKey(5, "e"));
    test:assertFalse(okc);
}

@test:Config {}
function jstoreMatchesJavaSet() {
    JStore s = newJStore(new CollKeyComparator(), UnknownCollection, "test");
    var [a1, e1] = s.put(new CollKey(1, "a"));
    test:assertEquals([collTag(a1), e1], ["1a", false]);
    var [a5, e5] = s.put(new CollKey(5, "a"));
    test:assertEquals([collTag(a5), e5], ["5a", false]);
    var [a1b, e1b] = s.put(new CollKey(1, "b"));
    test:assertEquals([collTag(a1b), e1b], ["1a", true]);
    test:assertEquals(s.len(), 2);
    test:assertTrue(s.contains(new CollKey(5, "z")));
    test:assertFalse(s.contains(new CollKey(9, "z")));
    test:assertEquals(s.values().length(), 2);

    any[] sorted = s.sortedSlice(function(any i, any j) returns boolean => (<CollKey>i).v > (<CollKey>j).v);
    test:assertEquals([collTag(sorted[0]), collTag(sorted[1])], ["5a", "1a"]);
}

@test:Config {}
function visitRecordIsAnIdentityMap() {
    // Two equal contexts, which an identity map keeps apart.
    PredictionContext a = newBaseSingletonPredictionContext(BasePredictionContextEMPTY, 5);
    PredictionContext b = newBaseSingletonPredictionContext(BasePredictionContextEMPTY, 5);
    test:assertTrue(a.'equals(b));
    test:assertFalse(a.id == b.id);
    VisitRecord vr = newVisitRecord();
    var [_, found] = vr.get(a);
    test:assertFalse(found);
    _ = vr.put(a, b);
    var [got, ok] = vr.get(a);
    test:assertTrue(ok);
    test:assertTrue(got === b);
    var [_, okb] = vr.get(b);
    test:assertFalse(okb);
    vr.release();
    VisitRecord again = newVisitRecord();
    test:assertTrue(again === vr);
    var [_, okAfter] = again.get(a);
    test:assertFalse(okAfter);
    again.release();
}

// Added after review R-14to21-1 and R-14to21-9.
@test:Config {}
function emptiedBucketsAreDeleted() {
    // JStore.remove: putting a value back after its bucket emptied puts it last
    JStore s = newJStore(new CollKeyComparator(), UnknownCollection, "test");
    _ = s.put(new CollKey(3, "a"));
    _ = s.put(new CollKey(2, "b"));
    s.remove(new CollKey(3, "x"));
    test:assertEquals(s.len(), 1);
    _ = s.put(new CollKey(3, "c"));
    any[] vs = s.values();
    test:assertEquals([collTag(vs[0]), collTag(vs[1])], ["2b", "3c"]);
    s.remove(new CollKey(9, "x"));
    test:assertEquals(s.len(), 2);

    // JMap.delete: the same for a map
    JMap m = newJMap(new CollKeyComparator(), UnknownCollection, "test");
    _ = m.put(new CollKey(3, "a"), "three");
    _ = m.put(new CollKey(2, "b"), "two");
    m.delete(new CollKey(3, "x"));
    _ = m.put(new CollKey(3, "c"), "tres");
    test:assertEquals(m.values(), ["two", "tres"]);
    m.delete(new CollKey(9, "x"));
    test:assertEquals(m.len(), 2);

    // JStore.get on a miss returns the key itself, as Go's does
    CollKey k = new (7, "k");
    var [got, found] = s.get(k);
    test:assertFalse(found);
    test:assertTrue(got === k);

    // each visits every value
    int count = 0;
    s.each(function(any v) returns boolean {
        count += 1;
        return true;
    });
    test:assertEquals(count, 2);

    JStore|error noComparator = trap newJStore((), UnknownCollection, "test");
    test:assertTrue(noComparator is error);
}

@test:Config {}
function visitRecordPoolReusesSeveralRecords() {
    VisitRecord a = newVisitRecord();
    VisitRecord b = newVisitRecord();
    test:assertFalse(a === b);
    a.release();
    b.release();
    VisitRecord c = newVisitRecord();
    VisitRecord d = newVisitRecord();
    test:assertTrue(c === a);
    test:assertTrue(d === b);
    c.release();
    d.release();
}
