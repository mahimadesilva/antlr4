// Tests for ported utils.go code whose results must match Java (PORTING.md D18). Expected
// hash values are Java's MurmurHash results, the same ones helpers_test.bal checks.

import ballerina/test;

function portedMurmur(int[] data) returns int {
    int h = murmurInit(0);
    foreach int v in data {
        h = murmurUpdate(h, v);
    }
    return murmurFinish(h, data.length());
}

@test:Config {}
function portedMurmurMatchesJava() {
    test:assertEquals(portedMurmur([]), 0);
    test:assertEquals(portedMurmur([0]), 593689054);
    test:assertEquals(portedMurmur([1]), -68075478);
    test:assertEquals(portedMurmur([-1]), 1982413648);
    test:assertEquals(portedMurmur([1, 2, 3]), -371750186);
    test:assertEquals(portedMurmur([2147483647, -2147483648]), 1850551076);
    test:assertEquals(portedMurmur([42, 7, 1000000, -5, 65535]), 1012444293);
}

@test:Config {}
function bitSetMatchesJava() {
    BitSet b = newBitSet();
    test:assertEquals(b.toString(), "{}");
    test:assertEquals(b.minValue(), -1);
    b.add(63);
    b.add(1);
    b.add(130);
    test:assertEquals(b.toString(), "{1, 63, 130}");
    test:assertEquals(b.length(), 3);
    test:assertEquals(b.minValue(), 1);
    test:assertTrue(b.contains(63));
    b.remove(130);
    BitSet c = newBitSet();
    c.add(1);
    c.add(63);
    test:assertTrue(b.'equals(c));
    c.or(b);
    test:assertEquals(c.toString(), "{1, 63}");
}
