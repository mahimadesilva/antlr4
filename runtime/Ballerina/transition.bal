// Copyright (c) 2012-2022 The ANTLR Project. All rights reserved.
// Use of this file is governed by the BSD 3-clause license that
// can be found in the LICENSE.txt file in the project root.

//  atom, set, epsilon, action, predicate, rule transitions.
//
//  <p>This is a one way link.  It emanates from a state (usually via a list of
//  transitions) and has a target state.</p>
//
//  <p>Since we never have to change the ATN transitions once we construct it,
//  the states. We'll use the term Edge for the DFA to distinguish them from
//  ATN transitions.</p>

public type Transition object {
    function getTarget() returns ATNState?;
    function setTarget(ATNState? s);
    function getIsEpsilon() returns boolean;
    function getLabel() returns IntervalSet?;
    function getSerializationType() returns int;
    public function matches(int symbol, int minVocabSymbol, int maxVocabSymbol) returns boolean;
};

public class BaseTransition {
    *Transition;

    ATNState? target = ();
    boolean isEpsilon = false;
    int label = 0;
    IntervalSet? intervalSet = ();
    int serializationType = 0;

    function getTarget() returns ATNState? {
        return self.target;
    }

    function setTarget(ATNState? s) {
        self.target = s;
    }

    function getIsEpsilon() returns boolean {
        return self.isEpsilon;
    }

    function getLabel() returns IntervalSet? {
        return self.intervalSet;
    }

    function getSerializationType() returns int {
        return self.serializationType;
    }

    public function matches(int _p1, int _p2, int _p3) returns boolean {
        panic error("Not implemented");
    }
}

public function newBaseTransition(ATNState? target) returns BaseTransition {

    if target is () {
        panic error("target cannot be nil.");
    }

    BaseTransition t = new;

    t.target = target;
    // Are we epsilon, action, sempred?
    t.isEpsilon = false;
    t.intervalSet = ();

    return t;
}

public const int TransitionEPSILON = 1;
public const int TransitionRANGE = 2;
public const int TransitionRULE = 3;
public const int TransitionPREDICATE = 4; // e.g., {isType(input.LT(1))}?
public const int TransitionATOM = 5;
public const int TransitionACTION = 6;
public const int TransitionSET = 7; // ~(A|B) or ~atom, wildcard, which convert to next 2
public const int TransitionNOTSET = 8;
public const int TransitionWILDCARD = 9;
public const int TransitionPRECEDENCE = 10;

//goland:noinspection GoUnusedGlobalVariable
public string[] TransitionserializationNames = [
    "INVALID",
    "EPSILON",
    "RANGE",
    "RULE",
    "PREDICATE",
    "ATOM",
    "ACTION",
    "SET",
    "NOT_SET",
    "WILDCARD",
    "PRECEDENCE"
];

//var TransitionserializationTypes struct {
//	EpsilonTransition int
//	RangeTransition int
//	RuleTransition int
//	PredicateTransition int
//	AtomTransition int
//	ActionTransition int
//	SetTransition int
//	NotSetTransition int
//	WildcardTransition int
//	PrecedencePredicateTransition int
//}{
//	TransitionEPSILON,
//	TransitionRANGE,
//	TransitionRULE,
//	TransitionPREDICATE,
//	TransitionATOM,
//	TransitionACTION,
//	TransitionSET,
//	TransitionNOTSET,
//	TransitionWILDCARD,
//	TransitionPRECEDENCE
//}

// AtomTransition
// TODO: make all transitions sets? no, should remove set edges
public distinct class AtomTransition {
    *Transition;

    BaseTransition base = new;

    function getTarget() returns ATNState? => self.base.getTarget();
    function setTarget(ATNState? s) => self.base.setTarget(s);
    function getIsEpsilon() returns boolean => self.base.getIsEpsilon();
    function getLabel() returns IntervalSet? => self.base.getLabel();
    function getSerializationType() returns int => self.base.getSerializationType();

    function makeLabel() returns IntervalSet {
        IntervalSet s = newIntervalSet();
        s.addOne(self.base.label);
        return s;
    }

    public function matches(int symbol, int _p2, int _p3) returns boolean {
        return self.base.label == symbol;
    }

    public function toString() returns string {
        return self.base.label.toString();
    }
}

public function newAtomTransition(ATNState? target, int intervalSet) returns AtomTransition {
    if target is () {
        panic error("target cannot be nil."); // K52
    }
    BaseTransition b = new;
    b.target = target;
    b.serializationType = TransitionATOM;
    b.label = intervalSet;
    b.isEpsilon = false;
    AtomTransition t = new;
    t.base = b;
    t.base.intervalSet = t.makeLabel();

    return t;
}

public distinct class RuleTransition {
    *Transition;

    BaseTransition base = new;
    ATNState? followState = ();
    int ruleIndex = 0;
    int precedence = 0;

    function getTarget() returns ATNState? => self.base.getTarget();
    function setTarget(ATNState? s) => self.base.setTarget(s);
    function getIsEpsilon() returns boolean => self.base.getIsEpsilon();
    function getLabel() returns IntervalSet? => self.base.getLabel();
    function getSerializationType() returns int => self.base.getSerializationType();

    public function matches(int _p1, int _p2, int _p3) returns boolean {
        return false;
    }
}

public function newRuleTransition(ATNState? ruleStart, int ruleIndex, int precedence, ATNState? followState) returns RuleTransition {
    if ruleStart is () {
        panic error("target cannot be nil."); // K52
    }
    BaseTransition b = new;
    b.target = ruleStart;
    b.isEpsilon = true;
    b.serializationType = TransitionRULE;
    RuleTransition t = new;
    t.base = b;
    t.ruleIndex = ruleIndex;
    t.precedence = precedence;
    t.followState = followState;
    return t;
}

public distinct class EpsilonTransition {
    *Transition;

    BaseTransition base = new;
    int outermostPrecedenceReturn = 0;

    function getTarget() returns ATNState? => self.base.getTarget();
    function setTarget(ATNState? s) => self.base.setTarget(s);
    function getIsEpsilon() returns boolean => self.base.getIsEpsilon();
    function getLabel() returns IntervalSet? => self.base.getLabel();
    function getSerializationType() returns int => self.base.getSerializationType();

    public function matches(int _p1, int _p2, int _p3) returns boolean {
        return false;
    }

    public function toString() returns string {
        return "epsilon";
    }
}

public function newEpsilonTransition(ATNState? target, int outermostPrecedenceReturn) returns EpsilonTransition {
    if target is () {
        panic error("target cannot be nil."); // K52
    }
    BaseTransition b = new;
    b.target = target;
    b.serializationType = TransitionEPSILON;
    b.isEpsilon = true;
    EpsilonTransition t = new;
    t.base = b;
    t.outermostPrecedenceReturn = outermostPrecedenceReturn;
    return t;
}

public distinct class RangeTransition {
    *Transition;

    BaseTransition base = new;
    int 'start = 0;
    int stop = 0;

    function getTarget() returns ATNState? => self.base.getTarget();
    function setTarget(ATNState? s) => self.base.setTarget(s);
    function getIsEpsilon() returns boolean => self.base.getIsEpsilon();
    function getLabel() returns IntervalSet? => self.base.getLabel();
    function getSerializationType() returns int => self.base.getSerializationType();

    function makeLabel() returns IntervalSet {
        IntervalSet s = newIntervalSet();
        s.addRange(self.'start, self.stop);
        return s;
    }

    public function matches(int symbol, int _p2, int _p3) returns boolean {
        return symbol >= self.'start && symbol <= self.stop;
    }

    public function toString() returns string {
        string[] sb = [];
        sb.push("'");
        sb.push(stringFromRune(self.'start));
        sb.push("'..'");
        sb.push(stringFromRune(self.stop));
        sb.push("'");
        return string:'join("", ...sb);
    }
}

public function newRangeTransition(ATNState? target, int 'start, int stop) returns RangeTransition {
    if target is () {
        panic error("target cannot be nil."); // K52
    }
    BaseTransition b = new;
    b.target = target;
    b.serializationType = TransitionRANGE;
    b.isEpsilon = false;
    RangeTransition t = new;
    t.base = b;
    t.'start = 'start;
    t.stop = stop;
    t.base.intervalSet = t.makeLabel();
    return t;
}

public type AbstractPredicateTransition object {
    *Transition;
    public function iAbstractPredicateTransitionFoo();
};

public class BaseAbstractPredicateTransition {
    *AbstractPredicateTransition;

    BaseTransition base = new;

    function getTarget() returns ATNState? => self.base.getTarget();
    function setTarget(ATNState? s) => self.base.setTarget(s);
    function getIsEpsilon() returns boolean => self.base.getIsEpsilon();
    function getLabel() returns IntervalSet? => self.base.getLabel();
    function getSerializationType() returns int => self.base.getSerializationType();
    public function matches(int symbol, int minVocabSymbol, int maxVocabSymbol) returns boolean => self.base.matches(symbol, minVocabSymbol, maxVocabSymbol);

    public function iAbstractPredicateTransitionFoo() {
    }
}

public function newBasePredicateTransition(ATNState? target) returns BaseAbstractPredicateTransition {
    if target is () {
        panic error("target cannot be nil."); // K52
    }
    BaseTransition b = new;
    b.target = target;
    BaseAbstractPredicateTransition t = new;
    t.base = b;
    return t;
}

public distinct class PredicateTransition {
    *AbstractPredicateTransition;

    BaseAbstractPredicateTransition base = new;
    boolean isCtxDependent = false;
    int ruleIndex = 0;
    int predIndex = 0;

    function getTarget() returns ATNState? => self.base.getTarget();
    function setTarget(ATNState? s) => self.base.setTarget(s);
    function getIsEpsilon() returns boolean => self.base.getIsEpsilon();
    function getLabel() returns IntervalSet? => self.base.getLabel();
    function getSerializationType() returns int => self.base.getSerializationType();
    public function iAbstractPredicateTransitionFoo() => self.base.iAbstractPredicateTransitionFoo();

    public function matches(int _p1, int _p2, int _p3) returns boolean {
        return false;
    }

    function getPredicate() returns Predicate {
        return newPredicate(self.ruleIndex, self.predIndex, self.isCtxDependent);
    }

    public function toString() returns string {
        return "pred_" + self.ruleIndex.toString() + ":" + self.predIndex.toString();
    }
}

public function newPredicateTransition(ATNState? target, int ruleIndex, int predIndex, boolean isCtxDependent) returns PredicateTransition {
    if target is () {
        panic error("target cannot be nil."); // K52
    }
    BaseTransition b = new;
    b.target = target;
    b.serializationType = TransitionPREDICATE;
    b.isEpsilon = true;
    BaseAbstractPredicateTransition a = new;
    a.base = b;
    PredicateTransition t = new;
    t.base = a;
    t.isCtxDependent = isCtxDependent;
    t.ruleIndex = ruleIndex;
    t.predIndex = predIndex;
    return t;
}

public distinct class ActionTransition {
    *Transition;

    BaseTransition base = new;
    boolean isCtxDependent = false;
    int ruleIndex = 0;
    int actionIndex = 0;
    int predIndex = 0;

    function getTarget() returns ATNState? => self.base.getTarget();
    function setTarget(ATNState? s) => self.base.setTarget(s);
    function getIsEpsilon() returns boolean => self.base.getIsEpsilon();
    function getLabel() returns IntervalSet? => self.base.getLabel();
    function getSerializationType() returns int => self.base.getSerializationType();

    public function matches(int _p1, int _p2, int _p3) returns boolean {
        return false;
    }

    public function toString() returns string {
        return "action_" + self.ruleIndex.toString() + ":" + self.actionIndex.toString();
    }
}

public function newActionTransition(ATNState? target, int ruleIndex, int actionIndex, boolean isCtxDependent) returns ActionTransition {
    if target is () {
        panic error("target cannot be nil."); // K52
    }
    BaseTransition b = new;
    b.target = target;
    b.serializationType = TransitionACTION;
    b.isEpsilon = true;
    ActionTransition t = new;
    t.base = b;
    t.isCtxDependent = isCtxDependent;
    t.ruleIndex = ruleIndex;
    t.actionIndex = actionIndex;
    return t;
}

public distinct class SetTransition {
    *Transition;

    BaseTransition base = new;

    function getTarget() returns ATNState? => self.base.getTarget();
    function setTarget(ATNState? s) => self.base.setTarget(s);
    function getIsEpsilon() returns boolean => self.base.getIsEpsilon();
    function getLabel() returns IntervalSet? => self.base.getLabel();
    function getSerializationType() returns int => self.base.getSerializationType();

    public function matches(int symbol, int _p2, int _p3) returns boolean {
        return (<IntervalSet>self.base.intervalSet).contains(symbol);
    }

    public function toString() returns string {
        return (<IntervalSet>self.base.intervalSet).toString();
    }
}

public function newSetTransition(ATNState? target, IntervalSet? set) returns SetTransition {
    if target is () {
        panic error("target cannot be nil."); // K52
    }
    BaseTransition b = new;
    b.target = target;
    b.serializationType = TransitionSET;
    SetTransition t = new;
    t.base = b;

    if set !is () {
        t.base.intervalSet = set;
    } else {
        IntervalSet s = newIntervalSet();
        t.base.intervalSet = s;
        s.addOne(TokenInvalidType);
    }
    return t;
}

public distinct class NotSetTransition {
    *Transition;

    SetTransition base = new;

    function getTarget() returns ATNState? => self.base.getTarget();
    function setTarget(ATNState? s) => self.base.setTarget(s);
    function getIsEpsilon() returns boolean => self.base.getIsEpsilon();
    function getLabel() returns IntervalSet? => self.base.getLabel();
    function getSerializationType() returns int => self.base.getSerializationType();

    public function matches(int symbol, int minVocabSymbol, int maxVocabSymbol) returns boolean {
        return symbol >= minVocabSymbol && symbol <= maxVocabSymbol && !(<IntervalSet>self.base.base.intervalSet).contains(symbol);
    }

    public function toString() returns string {
        return "~" + (<IntervalSet>self.base.base.intervalSet).toString();
    }
}

public function newNotSetTransition(ATNState? target, IntervalSet? set) returns NotSetTransition {
    if target is () {
        panic error("target cannot be nil."); // K52
    }
    BaseTransition b = new;
    b.target = target;
    b.serializationType = TransitionNOTSET;
    SetTransition s = new;
    s.base = b;
    NotSetTransition t = new;
    t.base = s;
    if set !is () {
        t.base.base.intervalSet = set;
    } else {
        IntervalSet i = newIntervalSet();
        t.base.base.intervalSet = i;
        i.addOne(TokenInvalidType);
    }

    return t;
}

public distinct class WildcardTransition {
    *Transition;

    BaseTransition base = new;

    function getTarget() returns ATNState? => self.base.getTarget();
    function setTarget(ATNState? s) => self.base.setTarget(s);
    function getIsEpsilon() returns boolean => self.base.getIsEpsilon();
    function getLabel() returns IntervalSet? => self.base.getLabel();
    function getSerializationType() returns int => self.base.getSerializationType();

    public function matches(int symbol, int minVocabSymbol, int maxVocabSymbol) returns boolean {
        return symbol >= minVocabSymbol && symbol <= maxVocabSymbol;
    }

    public function toString() returns string {
        return ".";
    }
}

public function newWildcardTransition(ATNState? target) returns WildcardTransition {
    if target is () {
        panic error("target cannot be nil."); // K52
    }
    BaseTransition b = new;
    b.target = target;
    b.serializationType = TransitionWILDCARD;
    WildcardTransition t = new;
    t.base = b;
    return t;
}

public distinct class PrecedencePredicateTransition {
    *AbstractPredicateTransition;

    BaseAbstractPredicateTransition base = new;
    int precedence = 0;

    function getTarget() returns ATNState? => self.base.getTarget();
    function setTarget(ATNState? s) => self.base.setTarget(s);
    function getIsEpsilon() returns boolean => self.base.getIsEpsilon();
    function getLabel() returns IntervalSet? => self.base.getLabel();
    function getSerializationType() returns int => self.base.getSerializationType();
    public function iAbstractPredicateTransitionFoo() => self.base.iAbstractPredicateTransitionFoo();

    public function matches(int _p1, int _p2, int _p3) returns boolean {
        return false;
    }

    function getPredicate() returns PrecedencePredicate {
        return newPrecedencePredicate(self.precedence);
    }

    public function toString() returns string {
        return self.precedence.toString() + " >= _p";
    }
}

public function newPrecedencePredicateTransition(ATNState? target, int precedence) returns PrecedencePredicateTransition {
    if target is () {
        panic error("target cannot be nil."); // K52
    }
    BaseTransition b = new;
    b.target = target;
    b.serializationType = TransitionPRECEDENCE;
    b.isEpsilon = true;
    BaseAbstractPredicateTransition a = new;
    a.base = b;
    PrecedencePredicateTransition t = new;
    t.base = a;
    t.precedence = precedence;
    return t;
}
