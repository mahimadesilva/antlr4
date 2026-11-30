// Copyright (c) 2012-2022 The ANTLR Project. All rights reserved.
// Use of this file is governed by the BSD 3-clause license that
// can be found in the LICENSE.txt file in the project root.

// Java 32-bit int arithmetic on Ballerina's 64-bit int. No Go counterpart (PORTING.md D1).
//
// Ballerina panics on 64-bit overflow, and the runtime follows Java's signed 32-bit hash
// values (PORTING.md Q8), so every wrap-around computation goes through these helpers.
// Results are always in the Java int range [-2^31, 2^31 - 1]. Inputs may be any int:
// only their low 32 bits are used, as a Java (int) cast would. Verified against Java's
// MurmurHash in experiment E1.

const int MASK32 = 0xFFFFFFFF;

// Reinterprets the low 32 bits of x as a signed Java int.
function toInt32(int x) returns int {
    int u = x & MASK32;
    return u >= 0x80000000 ? u - 0x100000000 : u;
}

// Java int a + b.
function add32(int a, int b) returns int {
    return toInt32((a & MASK32) + (b & MASK32));
}

// Java int a - b.
function sub32(int a, int b) returns int {
    return toInt32((a & MASK32) - (b & MASK32));
}

// Java int a * b. The full product of two 32-bit values can exceed 2^63 and panic, so b is
// split into 16-bit halves: each partial product stays below 2^48.
function mul32(int a, int b) returns int {
    int ua = a & MASK32;
    int ub = b & MASK32;
    int lo = ua * (ub & 0xFFFF);
    int hi = ((ua * (ub >> 16)) & 0xFFFF) << 16;
    return toInt32(lo + hi);
}

// Java int a << n (the count is masked to 5 bits, as on the JVM).
function shl32(int a, int n) returns int {
    return toInt32((a & MASK32) << (n & 31));
}

// Java int a >>> n.
function ushr32(int a, int n) returns int {
    return toInt32((a & MASK32) >> (n & 31));
}

// Java int a >> n.
function shr32(int a, int n) returns int {
    return toInt32(a) >> (n & 31);
}
