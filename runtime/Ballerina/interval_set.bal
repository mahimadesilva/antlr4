// Copyright (c) 2012-2022 The ANTLR Project. All rights reserved.
// Use of this file is governed by the BSD 3-clause license that
// can be found in the LICENSE.txt file in the project root.

public class Interval {
    public int 'start = 0;
    public int stop = 0;

    // Contains returns true if the given item is contained within the interval.
    public function contains(int item) returns boolean {
        return item >= self.'start && item < self.stop;
    }

    // String generates a string representation of the interval.
    public function toString() returns string {
        if self.'start == self.stop - 1 {
            return self.'start.toString();
        }

        return self.'start.toString() + ".." + (self.stop - 1).toString();
    }

    // Length returns the length of the interval.
    public function length() returns int {
        return self.stop - self.'start;
    }

    // The methods below are Java's Interval methods, used by Java's IntervalSet algorithms
    // (K19). They are written for Go's half-open intervals: Java's [a, b] is [Start, Stop)
    // with Stop = b+1.

    function 'equals(Interval other) returns boolean {
        return self.'start == other.'start && self.stop == other.stop;
    }

    // Java: this.a<other.a && this.b<other.a
    function startsBeforeDisjoint(Interval other) returns boolean {
        return self.'start < other.'start && self.stop <= other.'start;
    }

    // Java: this.a>other.b
    function startsAfterDisjoint(Interval other) returns boolean {
        return self.'start >= other.stop;
    }

    function disjoint(Interval other) returns boolean {
        return self.startsBeforeDisjoint(other) || self.startsAfterDisjoint(other);
    }

    // Java: this.a == other.b+1 || this.b == other.a-1
    function adjacent(Interval other) returns boolean {
        return self.'start == other.stop || self.stop == other.'start;
    }

    function union(Interval other) returns Interval {
        return newInterval(intMin(self.'start, other.'start), intMax(self.stop, other.stop));
    }
}

// NewInterval creates a new interval with the given start and stop values.
public function newInterval(int 'start, int stop) returns Interval {
    Interval i = new;
    i.'start = 'start;
    i.stop = stop;
    return i;
}

// IntervalSet represents a collection of [Intervals], which may be read-only.
public class IntervalSet {
    Interval[] intervals = [];
    boolean readOnly = false;

    public function 'equals(IntervalSet other) returns boolean {
        if self.intervals.length() != other.intervals.length() {
            return false;
        }

        foreach int k in 0 ..< self.intervals.length() {
            Interval v = self.intervals[k];
            if v.'start != other.intervals[k].'start || v.stop != other.intervals[k].stop {
                return false;
            }
        }

        return true;
    }

    function first() returns int {
        if self.intervals.length() == 0 {
            return TokenInvalidType;
        }

        return self.intervals[0].'start;
    }

    function addOne(int v) {
        self.addInterval(newInterval(v, v + 1));
    }

    function addRange(int l, int h) {
        self.addInterval(newInterval(l, h + 1));
    }

    // K19: Java's IntervalSet.add(Interval) on Go's half-open intervals, including its
    // comments. K39: Java's read-only check.
    function addInterval(Interval v) {
        if self.readOnly {
            panic error("can't alter readonly IntervalSet");
        }
        if v.stop <= v.'start {
            return;
        }
        // find position in list
        int k = 0;
        while k < self.intervals.length() {
            Interval r = self.intervals[k];
            if v.'equals(r) {
                return;
            }
            if v.adjacent(r) || !v.disjoint(r) {
                // next to each other, make a single larger interval
                Interval bigger = v.union(r);
                self.intervals[k] = bigger;
                // make sure we didn't just create an interval that
                // should be merged with next interval in list
                while k + 1 < self.intervals.length() {
                    Interval next = self.intervals[k + 1];
                    if !bigger.adjacent(next) && bigger.disjoint(next) {
                        break;
                    }

                    // if we bump up against or overlap next, merge
                    _ = self.intervals.remove(k + 1);
                    self.intervals[k] = bigger.union(next);
                }
                return;
            }
            if v.startsBeforeDisjoint(r) {
                // insert before r
                self.intervals = [...self.intervals.slice(0, k), v, ...self.intervals.slice(k)];
                return;
            }
            // if disjoint and after r, a future iteration will handle it
            k += 1;
        }
        // ok, must be after last interval (and disjoint from last interval)
        // just add it
        self.intervals.push(v);
    }

    function addSet(IntervalSet other) returns IntervalSet {
        if other.intervals.length() != 0 {
            foreach int k in 0 ..< other.intervals.length() {
                Interval i2 = other.intervals[k];
                self.addInterval(newInterval(i2.'start, i2.stop));
            }
        }
        return self;
    }

    function complement(int 'start, int stop) returns IntervalSet {
        IntervalSet result = newIntervalSet();
        result.addInterval(newInterval('start, stop + 1));
        foreach int j in 0 ..< self.intervals.length() {
            result.removeRange(self.intervals[j]);
        }
        return result;
    }

    function contains(int item) returns boolean {
        if self.intervals.length() == 0 {
            return false;
        }
        foreach int k in 0 ..< self.intervals.length() {
            if self.intervals[k].contains(item) {
                return true;
            }
        }
        return false;
    }

    function length() returns int {
        int iLen = 0;

        foreach Interval v in self.intervals {
            iLen += v.length();
        }

        return iLen;
    }

    // K19: the loop is Java's IntervalSet.subtract for a single interval to remove, on Go's
    // half-open intervals, including its comments. K39: Java's read-only check.
    function removeRange(Interval v) {
        if self.readOnly {
            panic error("can't alter readonly IntervalSet");
        }
        // K19: Java's subtract returns the set unchanged when the set to remove is empty.
        if v.stop <= v.'start {
            return;
        }
        if v.'start == v.stop - 1 {
            self.removeOne(v.'start);
        } else if self.intervals.length() != 0 {
            int k = 0;
            while k < self.intervals.length() {
                Interval ni = self.intervals[k];
                // intervals are ordered
                if v.stop <= ni.'start {
                    return;
                }

                if v.'start >= ni.stop {
                    k += 1;
                    continue;
                }

                Interval? beforeCurrent = ();
                Interval? afterCurrent = ();
                if v.'start > ni.'start {
                    beforeCurrent = newInterval(ni.'start, v.'start);
                }

                if v.stop < ni.stop {
                    afterCurrent = newInterval(v.stop, ni.stop);
                }

                if beforeCurrent !is () {
                    if afterCurrent !is () {
                        // split the current interval into two
                        self.intervals[k] = beforeCurrent;
                        self.intervals = [...self.intervals.slice(0, k + 1), afterCurrent, ...self.intervals.slice(k + 1)];
                        return;
                    } else {
                        // replace the current interval
                        self.intervals[k] = beforeCurrent;
                        k += 1;
                        continue;
                    }
                } else {
                    if afterCurrent !is () {
                        // replace the current interval
                        self.intervals[k] = afterCurrent;
                        return;
                    } else {
                        // remove the current interval (thus no need to increment resultI)
                        _ = self.intervals.remove(k);
                        continue;
                    }
                }
            }
        }
    }

    // K39: Java's read-only check.
    function removeOne(int v) {
        if self.readOnly {
            panic error("can't alter readonly IntervalSet");
        }
        if self.intervals.length() != 0 {
            foreach int k in 0 ..< self.intervals.length() {
                Interval ki = self.intervals[k];
                // intervals i ordered
                if v < ki.'start {
                    return;
                } else if v == ki.'start && v == ki.stop - 1 {
                    //				i.intervals.splice(k, 1)
                    _ = self.intervals.remove(k);
                    return;
                } else if v == ki.'start {
                    self.intervals[k] = newInterval(ki.'start + 1, ki.stop);
                    return;
                } else if v == ki.stop - 1 {
                    self.intervals[k] = newInterval(ki.'start, ki.stop - 1);
                    return;
                } else if v < ki.stop - 1 {
                    // K19: Java's remove(int) splits a..x..b into [a..x-1] and adds [x+1..b].
                    self.intervals[k] = newInterval(ki.'start, v);
                    self.addInterval(newInterval(v + 1, ki.stop));
                    return;
                }
            }
        }
    }

    public function toString() returns string {
        return self.stringVerbose((), (), false);
    }

    public function stringVerbose(string[]? literalNames, string[]? symbolicNames, boolean elemsAreChar) returns string {

        // K19: Java tests for an empty set; Go tests for a nil slice.
        if self.intervals.length() == 0 {
            return "{}";
        } else if literalNames !is () || symbolicNames !is () {
            return self.toTokenString(literalNames, symbolicNames);
        } else if elemsAreChar {
            return self.toCharString();
        }

        return self.toIndexString();
    }

    public function getIntervals() returns Interval[] {
        return self.intervals;
    }

    function toCharString() returns string {
        // K19: starts empty; Go's make([]string, len(i.intervals)) put empty strings first.
        string[] names = [];

        string[] sb = [];

        foreach int j in 0 ..< self.intervals.length() {
            Interval v = self.intervals[j];
            if v.stop == v.'start + 1 {
                if v.'start == TokenEOF {
                    names.push("<EOF>");
                } else {
                    sb.push("'");
                    sb.push(stringFromRune(v.'start));
                    sb.push("'");
                    names.push(string:'join("", ...sb));
                    sb = [];
                }
            } else {
                sb.push("'");
                sb.push(stringFromRune(v.'start));
                sb.push("'..'");
                sb.push(stringFromRune(v.stop - 1));
                sb.push("'");
                names.push(string:'join("", ...sb));
                sb = [];
            }
        }
        // K38: Java adds braces when the set has more than one element.
        if self.length() > 1 {
            return "{" + string:'join(", ", ...names) + "}";
        }

        return names[0];
    }

    function toIndexString() returns string {

        string[] names = [];
        foreach int j in 0 ..< self.intervals.length() {
            Interval v = self.intervals[j];
            if v.stop == v.'start + 1 {
                if v.'start == TokenEOF {
                    names.push("<EOF>");
                } else {
                    names.push(v.'start.toString());
                }
            } else {
                names.push(v.'start.toString() + ".." + (v.stop - 1).toString());
            }
        }
        // K38: Java adds braces when the set has more than one element.
        if self.length() > 1 {
            return "{" + string:'join(", ", ...names) + "}";
        }

        return names[0];
    }

    function toTokenString(string[]? literalNames, string[]? symbolicNames) returns string {
        string[] names = [];
        foreach Interval v in self.intervals {
            foreach int j in v.'start ..< v.stop {
                names.push(self.elementName(literalNames, symbolicNames, j));
            }
        }
        if names.length() > 1 {
            return "{" + string:'join(", ", ...names) + "}";
        }

        return names[0];
    }

    function elementName(string[]? literalNames, string[]? symbolicNames, int a) returns string {
        if a == TokenEOF {
            return "<EOF>";
        } else if a == TokenEpsilon {
            return "<EPSILON>";
        } else {
            // K19: Java's Vocabulary.getDisplayName: the literal name, then the symbolic
            // name, then the number. Go's "" stands for Java's null.
            if literalNames !is () && a >= 0 && a < literalNames.length() && literalNames[a] != "" {
                return literalNames[a];
            }

            if symbolicNames !is () && a >= 0 && a < symbolicNames.length() && symbolicNames[a] != "" {
                return symbolicNames[a];
            }

            return a.toString();
        }
    }
}

// NewIntervalSet creates a new empty, writable, interval set.
public function newIntervalSet() returns IntervalSet {

    IntervalSet i = new;

    i.intervals = [];
    i.readOnly = false;

    return i;
}
