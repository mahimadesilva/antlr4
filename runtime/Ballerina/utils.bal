// Copyright (c) 2012-2022 The ANTLR Project. All rights reserved.
// Use of this file is governed by the BSD 3-clause license that
// can be found in the LICENSE.txt file in the project root.

function intMin(int a, int b) returns int {
    if a < b {
        return a;
    }
    return b;
}

function intMax(int a, int b) returns int {
    if a > b {
        return a;
    }
    return b;
}

// A simple integer stack

public type IntStack int[];

public final error ErrEmptyStack = error("stack is empty");

public function intStackPop(IntStack s) returns int|error {
    int l = s.length() - 1;
    if l < 0 {
        return ErrEmptyStack;
    }
    int v = s[l];
    _ = s.pop();
    return v;
}

public function intStackPush(IntStack s, int e) {
    s.push(e);
}

const int bitsPerWord = 64;

function indexForBit(int bit) returns int {
    return bit / bitsPerWord;
}

//goland:noinspection GoUnusedExportedFunction,GoUnusedFunction
function wordForBit(int[] data, int bit) returns int {
    int idx = indexForBit(bit);
    if idx >= data.length() {
        return 0;
    }
    return data[idx];
}

function maskForBit(int bit) returns int {
    return 1 << (bit % bitsPerWord);
}

function wordsNeeded(int bit) returns int {
    return indexForBit(bit) + 1;
}

public class BitSet {
    int[] data = [];

    function add(int value) {
        int idx = indexForBit(value);
        if idx >= self.data.length() {
            int size = wordsNeeded(value);
            int[] data = [];
            data.setLength(size);
            foreach int i in 0 ..< intMin(data.length(), self.data.length()) {
                data[i] = self.data[i];
            }
            self.data = data;
        }
        self.data[idx] |= maskForBit(value);
    }

    function clear(int index) {
        int idx = indexForBit(index);
        if idx >= self.data.length() {
            return;
        }
        self.data[idx] &= ~maskForBit(index);
    }

    function or(BitSet set) {
        // Get min size necessary to represent the bits in both sets.
        int bLen = self.minLen();
        int setLen = set.minLen();
        int maxLen = intMax(bLen, setLen);
        if maxLen > self.data.length() {
            // Increase the size of len(b.data) to represent the bits in both sets.
            int[] data = [];
            data.setLength(maxLen);
            foreach int i in 0 ..< intMin(data.length(), self.data.length()) {
                data[i] = self.data[i];
            }
            self.data = data;
        }
        // len(b.data) is at least setLen.
        foreach int i in 0 ..< setLen {
            self.data[i] |= set.data[i];
        }
    }

    function remove(int value) {
        self.clear(value);
    }

    function contains(int value) returns boolean {
        int idx = indexForBit(value);
        if idx >= self.data.length() {
            return false;
        }
        return (self.data[idx] & maskForBit(value)) != 0;
    }

    function minValue() returns int {
        foreach int i in 0 ..< self.data.length() {
            int v = self.data[i];
            if v == 0 {
                continue;
            }
            return i * bitsPerWord + trailingZeros64(v);
        }
        // K36: follows Java's BitSet.nextSetBit(0), which returns -1 for an empty set.
        return -1;
    }

    function 'equals(any other) returns boolean {
        if other !is BitSet {
            return false;
        }
        BitSet otherBitSet = other;

        if self === otherBitSet {
            return true;
        }

        // We only compare set bits, so we cannot rely on the two slices having the same size. Its
        // possible for two BitSets to have different slice lengths but the same set bits. So we only
        // compare the relevant words and ignore the trailing zeros.
        int bLen = self.minLen();
        int otherLen = otherBitSet.minLen();

        if bLen != otherLen {
            return false;
        }

        foreach int i in 0 ..< bLen {
            if self.data[i] != otherBitSet.data[i] {
                return false;
            }
        }

        return true;
    }

    function minLen() returns int {
        int i = self.data.length();
        while i > 0 {
            if self.data[i - 1] != 0 {
                return i;
            }
            i -= 1;
        }
        return 0;
    }

    function length() returns int {
        int cnt = 0;
        foreach int val in self.data {
            cnt += onesCount64(val);
        }
        return cnt;
    }

    public function toString() returns string {
        string[] vals = [];

        foreach int i in 0 ..< self.data.length() {
            int v = self.data[i];
            while v != 0 {
                int n = trailingZeros64(v);
                vals.push((i * bitsPerWord + n).toString());
                v &= ~(1 << n);
            }
        }

        return "{" + string:'join(", ", ...vals) + "}";
    }
}

// NewBitSet creates a new bitwise set
// TODO: See if we can replace with the standard library's BitSet
public function newBitSet() returns BitSet {
    return new;
}

public class AltDict {
    map<any> data = {};

    public function get(string key0) returns any {
        string key = key0;
        key = "k-" + key;
        return self.data[key];
    }

    function put(string key0, any value) {
        string key = key0;
        key = "k-" + key;
        self.data[key] = value;
    }

    function values() returns any[] {
        any[] vs = [];
        vs.setLength(self.data.length());
        int i = 0;
        foreach any v in self.data {
            vs[i] = v;
            i += 1;
        }
        return vs;
    }
}

public function newAltDict() returns AltDict {
    AltDict d = new;
    d.data = {};
    return d;
}

public function escapeWhitespace(string s0, boolean escapeSpaces) returns string {
    string s = s0;

    s = replaceAll(s, "\t", "\\t");
    s = replaceAll(s, "\n", "\\n");
    s = replaceAll(s, "\r", "\\r");
    if escapeSpaces {
        s = replaceAll(s, " ", "\u{00B7}");
    }
    return s;
}

//goland:noinspection GoUnusedExportedFunction
public function terminalNodeToStringArray(TerminalNode[] sa) returns string[] {
    string[] st = [];
    st.setLength(sa.length());

    foreach int i in 0 ..< sa.length() {
        TerminalNode s = sa[i];
        st[i] = sprint(s);
    }

    return st;
}

//goland:noinspection GoUnusedExportedFunction
public function printArrayJavaStyle(string[] sa) returns string {
    string[] buffer = [];

    buffer.push("[");

    foreach int i in 0 ..< sa.length() {
        string s = sa[i];
        buffer.push(s);
        if i != sa.length() - 1 {
            buffer.push(", ");
        }
    }

    buffer.push("]");

    return string:'join("", ...buffer);
}

// murmur hash
function murmurInit(int seed) returns int {
    return seed;
}

// K1: computes Java's signed 32-bit MurmurHash through the int32.bal helpers; Go returns
// the same bits as an unsigned value.
function murmurUpdate(int h, int value) returns int {
    final int c1 = 0xCC9E2D51;
    final int c2 = 0x1B873593;
    final int r1 = 15;
    final int r2 = 13;
    final int m = 5;
    final int n = 0xE6546B64;

    int k = toInt32(value);
    k = mul32(k, c1);
    k = shl32(k, r1) | ushr32(k, 32 - r1);
    k = mul32(k, c2);

    int hash = toInt32(h) ^ k;
    hash = shl32(hash, r2) | ushr32(hash, 32 - r2);
    hash = add32(mul32(hash, m), n);
    return hash;
}

function murmurFinish(int h, int numberOfWords) returns int {
    int hash = toInt32(h);
    hash ^= shl32(numberOfWords, 2);
    hash ^= ushr32(hash, 16);
    hash = mul32(hash, 0x85ebca6b);
    hash ^= ushr32(hash, 13);
    hash = mul32(hash, 0xc2b2ae35);
    hash ^= ushr32(hash, 16);

    return hash;
}

// isDirectory is not ported: its only caller is in statistics.go (PORTING.md D4).

// intSlicesEqual returns true if the two slices of ints are equal, and is a little
// faster than slices.Equal.
function intSlicesEqual(int[]? s1, int[]? s2) returns boolean {
    if s1 is () && s2 is () {
        return true;
    }
    if s1 is () || s2 is () {
        return false;
    }
    if s1.length() == 0 && s2.length() == 0 {
        return true;
    }

    if s1.length() == 0 || s2.length() == 0 || s1.length() != s2.length() {
        return false;
    }
    // If the slices are using the same memory, then they are the same slice
    if s1 === s2 {
        return true;
    }
    foreach int i in 0 ..< s1.length() {
        int v = s1[i];
        if v != s2[i] {
            return false;
        }
    }
    return true;
}

function pcSliceEqual(PredictionContext?[]? s1, PredictionContext?[]? s2) returns boolean {
    if s1 is () && s2 is () {
        return true;
    }
    if s1 is () || s2 is () {
        return false;
    }
    if s1.length() == 0 && s2.length() == 0 {
        return true;
    }
    if s1.length() == 0 || s2.length() == 0 || s1.length() != s2.length() {
        return false;
    }
    // If the slices are using the same memory, then they are the same slice
    if s1 === s2 {
        return true;
    }
    foreach int i in 0 ..< s1.length() {
        PredictionContext? v = s1[i];
        if v is () {
            // A method can't be called on nil. Go's nil receiver equals only a nil argument
            // (and would crash on a non-nil one); Java's Arrays.equals returns false.
            if s2[i] !is () {
                return false;
            }
        } else if !v.'equals(s2[i]) {
            return false;
        }
    }
    return true;
}
