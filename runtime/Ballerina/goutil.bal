// Copyright (c) 2012-2022 The ANTLR Project. All rights reserved.
// Use of this file is governed by the BSD 3-clause license that
// can be found in the LICENSE.txt file in the project root.

// Replacements for the Go standard library functions the runtime uses. No Go counterpart
// (PORTING.md D2). Each helper reproduces the Go function's result, except sortSlice, which
// is stable like Java's sort (PORTING.md D2).

import ballerina/lang.value;

// Go strings.Replace(s, old, new, -1). lang.string has no replace (E19), and lang.regexp
// would treat old as a pattern. As in Go, an empty old matches at the start of s and after
// each character.
function replaceAll(string s, string oldStr, string newStr) returns string {
    string[] parts = [];
    if oldStr == "" {
        parts.push(newStr);
        foreach string:Char c in s {
            parts.push(c);
            parts.push(newStr);
        }
        return string:'join("", ...parts);
    }
    int i = 0;
    int? j = s.indexOf(oldStr, i);
    while j is int {
        parts.push(s.substring(i, j));
        parts.push(newStr);
        i = j + oldStr.length();
        j = s.indexOf(oldStr, i);
    }
    parts.push(s.substring(i));
    return string:'join("", ...parts);
}

// Go fmt.Sprint(v) for a single operand: "<nil>" for nil, Go's [a b] format for slices, and
// otherwise value:toString, which calls the value's toString() method when its class has
// one (E27). The types are (any|error) because an array literal whose only contextual type
// is any gets the type (any|error)[], which is not an any[] (E31).
function sprint(any|error v) returns string {
    if v is () {
        return "<nil>";
    }
    if v is (any|error)[] {
        return sprintSlice(v);
    }
    if v is error {
        // Go prints err.Error()
        return v.message();
    }
    return value:toString(v);
}

// Go fmt.Sprint / %v on a slice: elements formatted by sprint, separated by spaces, in
// brackets. Ballerina's array toString prints [a,b] instead (E12).
function sprintSlice((any|error)[] s) returns string {
    string[] parts = [];
    foreach any|error v in s {
        parts.push(sprint(v));
    }
    return "[" + string:'join(" ", ...parts) + "]";
}

// Go sort.Slice(s, less). lang.array:sort takes a key function, not a comparator. This is a
// stable merge sort, like Java's List.sort; Go's sort.Slice is not stable (PORTING.md D2).
// A typed array such as Item[] can be passed as any[] (E29).
function sortSlice(any[] s, function (any, any) returns boolean less) {
    int n = s.length();
    if n < 2 {
        return;
    }
    any[] src = s.slice(0);
    int width = 1;
    while width < n {
        any[] dst = [];
        int lo = 0;
        while lo < n {
            int mid = int:min(lo + width, n);
            int hi = int:min(lo + 2 * width, n);
            int i = lo;
            int j = mid;
            while i < mid && j < hi {
                if less(src[j], src[i]) {
                    dst.push(src[j]);
                    j += 1;
                } else {
                    dst.push(src[i]);
                    i += 1;
                }
            }
            while i < mid {
                dst.push(src[i]);
                i += 1;
            }
            while j < hi {
                dst.push(src[j]);
                j += 1;
            }
            lo = hi;
        }
        src = dst;
        width *= 2;
    }
    foreach int k in 0 ..< n {
        s[k] = src[k];
    }
}

// Go string(rune(r)): U+FFFD for a surrogate, a negative value or a value above 0x10FFFF,
// where string:fromCodePointInt returns an error (E4). The range is checked here because
// string:fromCodePointInt keeps only the low 32 bits of its argument before checking it,
// so 0x100000041 would give "A" (E32).
function stringFromRune(int r) returns string {
    if !isValidCodePoint(r) {
        return "\u{FFFD}";
    }
    string|error s = string:fromCodePointInt(r);
    return s is string ? s : "\u{FFFD}";
}

// Go string(runes) for a []rune, with U+FFFD for each invalid code point.
function stringFromRunes(int[] runes) returns string {
    boolean allValid = true;
    foreach int r in runes {
        if !isValidCodePoint(r) {
            allValid = false;
            break;
        }
    }
    if allValid {
        string|error s = string:fromCodePointInts(runes);
        if s is string {
            return s;
        }
    }
    string[] parts = [];
    foreach int r in runes {
        parts.push(stringFromRune(r));
    }
    return string:'join("", ...parts);
}

// A Unicode scalar value: 0 to 0x10FFFF, excluding the surrogates 0xD800 to 0xDFFF.
function isValidCodePoint(int r) returns boolean {
    return r >= 0 && r <= 0x10FFFF && (r < 0xD800 || r > 0xDFFF);
}

// Go math/bits.OnesCount64, treating x as an unsigned 64-bit value.
function onesCount64(int x) returns int {
    int n = 0;
    int v = x;
    while v != 0 {
        n += v & 1;
        v = v >>> 1;
    }
    return n;
}

// Go math/bits.TrailingZeros64: 64 for 0.
function trailingZeros64(int x) returns int {
    if x == 0 {
        return 64;
    }
    int n = 0;
    int v = x;
    while (v & 1) == 0 {
        v = v >>> 1;
        n += 1;
    }
    return n;
}

// Decodes UTF-8 bytes into code points as Java's CharStreams.fromFileName does: the JVM's
// UTF-8 decoder (sun.nio.cs.UTF_8) with CodingErrorAction.REPLACE, which writes one U+FFFD
// for each malformed sequence it reports (K43, E36, E53). Go's NewFileStream reads runes with
// bufio.ReadRune, which gives one U+FFFD per invalid byte; io:fileReadString also rewrites
// line ends (E53), and string:fromBytes fails on malformed input. The branches and the
// lengths of the malformed sequences follow UTF_8.Decoder.decodeArrayLoop and malformedN.
// CharStreams decodes 4096 bytes at a time, but a sequence split across buffers decodes as
// in one buffer, so this decodes the whole input at once: a sequence cut short by the end
// of the input is one U+FFFD (CharsetDecoder.decode with endOfInput).
function decodeUtf8(byte[] bytes) returns int[] {
    int[] cps = [];
    int n = bytes.length();
    int sp = 0;
    while sp < n {
        int b1 = bytes[sp];
        int remaining = n - sp;
        if b1 < 0x80 {
            // 1 byte, 7 bits: 0xxxxxxx
            cps.push(b1);
            sp += 1;
        } else if b1 >= 0xC2 && b1 <= 0xDF {
            // 2 bytes, 11 bits: 110xxxxx 10xxxxxx
            if remaining < 2 {
                cps.push(0xFFFD);
                sp = n;
            } else {
                int b2 = bytes[sp + 1];
                if !isUtf8Continuation(b2) {
                    cps.push(0xFFFD);
                    sp += 1;
                } else {
                    cps.push(((b1 & 0x1F) << 6) | (b2 & 0x3F));
                    sp += 2;
                }
            }
        } else if b1 >= 0xE0 && b1 <= 0xEF {
            // 3 bytes, 16 bits: 1110xxxx 10xxxxxx 10xxxxxx
            if remaining < 3 {
                if remaining > 1 && isMalformed3Prefix(b1, bytes[sp + 1]) {
                    cps.push(0xFFFD);
                    sp += 1;
                } else {
                    cps.push(0xFFFD);
                    sp = n;
                }
            } else {
                int b2 = bytes[sp + 1];
                int b3 = bytes[sp + 2];
                if isMalformed3Prefix(b1, b2) {
                    cps.push(0xFFFD);
                    sp += 1;
                } else if !isUtf8Continuation(b3) {
                    cps.push(0xFFFD);
                    sp += 2;
                } else {
                    int c = ((b1 & 0x0F) << 12) | ((b2 & 0x3F) << 6) | (b3 & 0x3F);
                    // An encoded surrogate is one malformed sequence of 3 bytes.
                    cps.push(c >= 0xD800 && c <= 0xDFFF ? 0xFFFD : c);
                    sp += 3;
                }
            }
        } else if b1 >= 0xF0 && b1 <= 0xF7 {
            // 4 bytes, 21 bits: 11110xxx 10xxxxxx 10xxxxxx 10xxxxxx
            if remaining < 4 {
                if b1 > 0xF4 || remaining > 1 && isMalformed4Prefix(b1, bytes[sp + 1]) {
                    cps.push(0xFFFD);
                    sp += 1;
                } else if remaining > 2 && !isUtf8Continuation(bytes[sp + 2]) {
                    cps.push(0xFFFD);
                    sp += 2;
                } else {
                    cps.push(0xFFFD);
                    sp = n;
                }
            } else {
                int b2 = bytes[sp + 1];
                int b3 = bytes[sp + 2];
                int b4 = bytes[sp + 3];
                int uc = ((b1 & 0x07) << 18) | ((b2 & 0x3F) << 12) | ((b3 & 0x3F) << 6) | (b4 & 0x3F);
                if isUtf8Continuation(b2) && isUtf8Continuation(b3) && isUtf8Continuation(b4)
                        && uc >= 0x10000 && uc <= 0x10FFFF {
                    cps.push(uc);
                    sp += 4;
                } else if b1 > 0xF4 || isMalformed4Prefix(b1, b2) {
                    // UTF_8.malformedN(src, 4)
                    cps.push(0xFFFD);
                    sp += 1;
                } else if !isUtf8Continuation(b3) {
                    cps.push(0xFFFD);
                    sp += 2;
                } else {
                    cps.push(0xFFFD);
                    sp += 3;
                }
            }
        } else {
            // A continuation byte, 0xC0, 0xC1 or 0xF8 to 0xFF as the first byte.
            cps.push(0xFFFD);
            sp += 1;
        }
    }
    return cps;
}

function isUtf8Continuation(int b) returns boolean => (b & 0xC0) == 0x80;

// UTF_8.isMalformed3_2: the first two bytes can't start a 3-byte sequence (an overlong
// 0xE0 0x80..0x9F, or no continuation byte).
function isMalformed3Prefix(int b1, int b2) returns boolean
    => (b1 == 0xE0 && (b2 & 0xE0) == 0x80) || !isUtf8Continuation(b2);

// UTF_8.isMalformed4_2: the first two bytes can't start a 4-byte sequence (an overlong
// 0xF0 0x80..0x8F, above U+10FFFF with 0xF4 0x90..0xBF, or no continuation byte).
function isMalformed4Prefix(int b1, int b2) returns boolean
    => (b1 == 0xF0 && (b2 < 0x90 || b2 > 0xBF)) || (b1 == 0xF4 && (b2 & 0xF0) != 0x80)
        || !isUtf8Continuation(b2);
