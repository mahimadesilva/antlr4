// Copyright (c) 2012-2022 The ANTLR Project. All rights reserved.
// Use of this file is governed by the BSD 3-clause license that
// can be found in the LICENSE.txt file in the project root.

// This file contains all the implementations of custom comparators used for generic collections when the
// Hash() and Equals() funcs supplied by the struct objects themselves need to be overridden. Normally, we would
// put the comparators in the source file for the struct themselves, but given the organization of this code is
// sorta kinda based upon the Java code, I found it confusing trying to find out which comparator was where and used by
// which instantiation of a collection. For instance, an Array2DHashSet in the Java source, when used with ATNConfig
// collections requires three different comparators depending on what the collection is being used for. Collecting - pun intended -
// all the comparators here, makes it much easier to see which implementation of hash and equals is used by which collection.
// It also makes it easy to verify that the Hash() and Equals() functions marry up with the Java implementations.

// ObjEqComparator is the equivalent of the Java ObjectEqualityComparator, which is the default instance of
// Equality comparator. We do not have inheritance in Go, only interfaces, so we use generics to enforce some
// type safety and avoid having to implement this for every type that we want to perform comparison on.
//
// This comparator works by using the standard Hash() and Equals() methods of the type T that is being compared. Which
// allows us to use it in any collection instance that does not require a special hash or equals implementation.
public class ObjEqComparator {
    *Comparator;

    // Equals2 delegates to the Equals() method of type T
    public function equals2(any o1, any o2) returns boolean {
        return (<Collectable>o1).'equals(<Collectable?>o2);
    }

    // Hash1 delegates to the Hash() method of type T
    public function hash1(any o) returns int {

        return (<Collectable>o).hash();
    }
}

ObjEqComparator aStateEqInst = new;
ObjEqComparator aConfEqInst = new;

// aConfCompInst is the comparator used for the ATNConfigSet for the configLookup cache
ATNConfigComparator aConfCompInst = new;
BaseATNConfigComparator atnConfCompInst = new;
ObjEqComparator dfaStateEqInst = new;
ObjEqComparator semctxEqInst = new;
ATNAltConfigComparator atnAltCfgEqInst = new;
ObjEqComparator pContextEqInst = new;

public class SemCComparator {
}

// ATNConfigComparator is used as the comparator for the configLookup field of an ATNConfigSet
// and has a custom Equals() and Hash() implementation, because equality is not based on the
// standard Hash() and Equals() methods of the ATNConfig type.
public class ATNConfigComparator {
    *Comparator;

    // Equals2 is a custom comparator for ATNConfigs specifically for configLookup
    public function equals2(any o1, any o2) returns boolean {

        // Same pointer, must be equal, even if both nil
        //
        if o1 === o2 {
            return true;

        }

        // If either are nil, but not both, then the result is false
        //
        if o1 is () || o2 is () {
            return false;
        }

        ATNConfig c1 = <ATNConfig>o1;
        ATNConfig c2 = <ATNConfig>o2;
        return (<ATNState>c1.getState()).getStateNumber() == (<ATNState>c2.getState()).getStateNumber() &&
            c1.getAlt() == c2.getAlt() &&
            (<SemanticContext>c1.getSemanticContext()).'equals(c2.getSemanticContext());
    }

    // Hash1 is custom hash implementation for ATNConfigs specifically for configLookup
    public function hash1(any o) returns int {

        ATNConfig c = <ATNConfig>o;
        // K27: Java's 32-bit int arithmetic (Q8); Go computed 31*hash + x in 64 bits.
        int hash = 7;
        hash = add32(mul32(31, hash), (<ATNState>c.getState()).getStateNumber());
        hash = add32(mul32(31, hash), c.getAlt());
        hash = add32(mul32(31, hash), (<SemanticContext>c.getSemanticContext()).hash());
        return hash;
    }
}

// ATNAltConfigComparator is used as the comparator for mapping configs to Alt Bitsets
public class ATNAltConfigComparator {
    *Comparator;

    // Equals2 is a custom comparator for ATNConfigs specifically for configLookup
    public function equals2(any o1, any o2) returns boolean {

        // Same pointer, must be equal, even if both nil
        //
        if o1 === o2 {
            return true;

        }

        // If either are nil, but not both, then the result is false
        //
        if o1 is () || o2 is () {
            return false;
        }

        ATNConfig c1 = <ATNConfig>o1;
        ATNConfig c2 = <ATNConfig>o2;
        return (<ATNState>c1.getState()).getStateNumber() == (<ATNState>c2.getState()).getStateNumber() &&
            (<PredictionContext>c1.getContext()).'equals(c2.getContext());
    }

    // Hash1 is custom hash implementation for ATNConfigs specifically for configLookup
    public function hash1(any o) returns int {
        ATNConfig c = <ATNConfig>o;
        int h = murmurInit(7);
        h = murmurUpdate(h, (<ATNState>c.getState()).getStateNumber());
        h = murmurUpdate(h, (<PredictionContext>c.getContext()).hash());
        return murmurFinish(h, 2);
    }
}

// BaseATNConfigComparator is used as the comparator for the configLookup field of a ATNConfigSet
// and has a custom Equals() and Hash() implementation, because equality is not based on the
// standard Hash() and Equals() methods of the ATNConfig type.
public class BaseATNConfigComparator {
    *Comparator;

    // Equals2 is a custom comparator for ATNConfigs specifically for baseATNConfigSet
    public function equals2(any o1, any o2) returns boolean {

        // Same pointer, must be equal, even if both nil
        //
        if o1 === o2 {
            return true;

        }

        // If either are nil, but not both, then the result is false
        //
        if o1 is () || o2 is () {
            return false;
        }

        ATNConfig c1 = <ATNConfig>o1;
        ATNConfig c2 = <ATNConfig>o2;
        return (<ATNState>c1.getState()).getStateNumber() == (<ATNState>c2.getState()).getStateNumber() &&
            c1.getAlt() == c2.getAlt() &&
            (<SemanticContext>c1.getSemanticContext()).'equals(c2.getSemanticContext());
    }

    // Hash1 is custom hash implementation for ATNConfigs specifically for configLookup, but in fact just
    // delegates to the standard Hash() method of the ATNConfig type.
    public function hash1(any o) returns int {
        return (<ATNConfig>o).hash();
    }
}
