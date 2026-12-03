// Copyright (c) 2012-2022 The ANTLR Project. All rights reserved.
// Use of this file is governed by the BSD 3-clause license that
// can be found in the LICENSE.txt file in the project root.

// SemanticContext is a tree structure used to record the semantic context in which
//
//	an ATN configuration is valid.  It's either a single predicate,
//	a conjunction p1 && p2, or a sum of products p1 || p2.
//
//	I have scoped the AND, OR, and Predicate subclasses of
//	[SemanticContext] within the scope of this outer ``class''
public type SemanticContext object {
    public function 'equals(Collectable? other) returns boolean;
    public function hash() returns int;

    function evaluate(Recognizer parser, RuleContext? outerContext) returns boolean;
    function evalPrecedence(Recognizer parser, RuleContext? outerContext) returns SemanticContext?;

    public function toString() returns string;
};

public function semanticContextandContext(SemanticContext? a, SemanticContext? b) returns SemanticContext? {
    if a is () || a === SemanticContextNone {
        return b;
    }
    if b is () || b === SemanticContextNone {
        return a;
    }
    AND result = newAND(a, b);
    if result.opnds.length() == 1 {
        return result.opnds[0];
    }

    return result;
}

public function semanticContextorContext(SemanticContext? a, SemanticContext? b) returns SemanticContext? {
    if a is () {
        return b;
    }
    if b is () {
        return a;
    }
    if a === SemanticContextNone || b === SemanticContextNone {
        return SemanticContextNone;
    }
    OR result = newOR(a, b);
    if result.opnds.length() == 1 {
        return result.opnds[0];
    }

    return result;
}

public distinct class Predicate {
    *SemanticContext;

    int ruleIndex = 0;
    int predIndex = 0;
    boolean isCtxDependent = false;

    function evalPrecedence(Recognizer _p1, RuleContext? _p2) returns SemanticContext? {
        return self;
    }

    function evaluate(Recognizer parser, RuleContext? outerContext) returns boolean {

        RuleContext? localctx = ();

        if self.isCtxDependent {
            localctx = outerContext;
        }

        return parser.sempred(localctx, self.ruleIndex, self.predIndex);
    }

    public function 'equals(Collectable? other) returns boolean {
        if self === other {
            return true;
        } else if other !is Predicate {
            return false;
        } else {
            return self.ruleIndex == other.ruleIndex &&
                self.predIndex == other.predIndex &&
                self.isCtxDependent == other.isCtxDependent;
        }
    }

    public function hash() returns int {
        int h = murmurInit(0);
        h = murmurUpdate(h, self.ruleIndex);
        h = murmurUpdate(h, self.predIndex);
        if self.isCtxDependent {
            h = murmurUpdate(h, 1);
        } else {
            h = murmurUpdate(h, 0);
        }
        return murmurFinish(h, 3);
    }

    public function toString() returns string {
        return "{" + self.ruleIndex.toString() + ":" + self.predIndex.toString() + "}?";
    }
}

public function newPredicate(int ruleIndex, int predIndex, boolean isCtxDependent) returns Predicate {
    Predicate p = new;

    p.ruleIndex = ruleIndex;
    p.predIndex = predIndex;
    p.isCtxDependent = isCtxDependent; // e.g., $i ref in pred
    return p;
}

//The default {@link SemanticContext}, which is semantically equivalent to
//a predicate of the form {@code {true}?}.

public Predicate SemanticContextNone = newPredicate(-1, -1, false);

public distinct class PrecedencePredicate {
    *SemanticContext;

    int precedence = 0;

    function evaluate(Recognizer parser, RuleContext? outerContext) returns boolean {
        return parser.precpred(outerContext, self.precedence);
    }

    function evalPrecedence(Recognizer parser, RuleContext? outerContext) returns SemanticContext? {
        if parser.precpred(outerContext, self.precedence) {
            return SemanticContextNone;
        }

        return ();
    }

    function compareTo(PrecedencePredicate other) returns int {
        return self.precedence - other.precedence;
    }

    public function 'equals(Collectable? other) returns boolean {

        if other !is PrecedencePredicate {
            return false;
        }
        PrecedencePredicate op = other;

        if self === op {
            return true;
        }

        return self.precedence == other.precedence;
    }

    public function hash() returns int {
        int h = 1;
        h = add32(mul32(31, h), toInt32(self.precedence));
        return h;
    }

    public function toString() returns string {
        return "{" + self.precedence.toString() + ">=prec}?";
    }
}

public function newPrecedencePredicate(int precedence) returns PrecedencePredicate {

    PrecedencePredicate p = new;
    p.precedence = precedence;

    return p;
}

public function precedencePredicatefilterPrecedencePredicates(JStore set) returns PrecedencePredicate[] {
    PrecedencePredicate[] result = [];

    set.each(function(any v) returns boolean {
        if v is PrecedencePredicate {
            result.push(v);
        }
        return true;
    });

    // Java removes each precedence predicate from the collection it filters (K20).
    foreach PrecedencePredicate p in result {
        set.remove(p);
    }

    return result;
}

// A semantic context which is true whenever none of the contained contexts
// is false.`

public distinct class AND {
    *SemanticContext;

    SemanticContext[] opnds = [];

    public function 'equals(Collectable? other) returns boolean {
        if self === other {
            return true;
        }
        if other !is AND {
            return false;
        } else {
            // Java's Arrays.equals compares the lengths first (K20).
            if self.opnds.length() != other.opnds.length() {
                return false;
            }
            foreach int i in 0 ..< other.opnds.length() {
                SemanticContext v = other.opnds[i];
                if !self.opnds[i].'equals(v) {
                    return false;
                }
            }
            return true;
        }
    }

    // {@inheritDoc}
    //
    // <p>
    // The evaluation of predicates by a context is short-circuiting, but
    // unordered.</p>
    function evaluate(Recognizer parser, RuleContext? outerContext) returns boolean {
        foreach int i in 0 ..< self.opnds.length() {
            if !self.opnds[i].evaluate(parser, outerContext) {
                return false;
            }
        }
        return true;
    }

    function evalPrecedence(Recognizer parser, RuleContext? outerContext) returns SemanticContext? {
        boolean differs = false;
        SemanticContext[] operands = [];

        foreach int i in 0 ..< self.opnds.length() {
            SemanticContext context = self.opnds[i];
            SemanticContext? evaluated = context.evalPrecedence(parser, outerContext);
            differs = differs || (evaluated !== context);
            if evaluated is () {
                // The AND context is false if any element is false
                return ();
            } else if evaluated !== SemanticContextNone {
                // Reduce the result by Skipping true elements
                operands.push(evaluated);
            }
        }
        if !differs {
            return self;
        }

        if operands.length() == 0 {
            // all elements were true, so the AND context is true
            return SemanticContextNone;
        }

        SemanticContext? result = ();

        foreach SemanticContext o in operands {
            if result is () {
                result = o;
            } else {
                result = semanticContextandContext(result, o);
            }
        }

        return result;
    }

    public function hash() returns int {
        int h = murmurInit(37); // Init with a value different from OR
        foreach SemanticContext op in self.opnds {
            h = murmurUpdate(h, op.hash());
        }
        return murmurFinish(h, self.opnds.length());
    }

    public function toString() returns string {
        string[] s = [];

        foreach SemanticContext o in self.opnds {
            s.push(o.toString());
        }

        // Java's Utils.join(opnds, "&&") (K20).
        return string:'join("&&", ...s);
    }
}

public function newAND(SemanticContext a, SemanticContext b) returns AND {

    JStore operands = newJStore(semctxEqInst, SemanticContextCollection, "NewAND() operands");
    if a is AND {
        foreach SemanticContext o in a.opnds {
            _ = operands.put(o);
        }
    } else {
        _ = operands.put(a);
    }

    if b is AND {
        foreach SemanticContext o in b.opnds {
            _ = operands.put(o);
        }
    } else {
        _ = operands.put(b);
    }
    PrecedencePredicate[] precedencePredicates = precedencePredicatefilterPrecedencePredicates(operands);
    if precedencePredicates.length() > 0 {
        // interested in the transition with the lowest precedence
        PrecedencePredicate? reduced = ();

        foreach PrecedencePredicate p in precedencePredicates {
            if reduced is () || p.precedence < reduced.precedence {
                reduced = p;
            }
        }

        _ = operands.put(reduced);
    }

    any[] vs = operands.values();
    SemanticContext[] opnds = [];
    foreach any v in vs {
        opnds.push(<SemanticContext>v);
    }

    AND and = new;
    and.opnds = opnds;

    return and;
}

//
// A semantic context which is true whenever at least one of the contained
// contexts is true.
//

public distinct class OR {
    *SemanticContext;

    SemanticContext[] opnds = [];

    public function hash() returns int {
        int h = murmurInit(41); // Init with o value different from AND
        foreach SemanticContext op in self.opnds {
            h = murmurUpdate(h, op.hash());
        }
        return murmurFinish(h, self.opnds.length());
    }

    public function 'equals(Collectable? other) returns boolean {
        if self === other {
            return true;
        } else if other !is OR {
            return false;
        } else {
            // Java's Arrays.equals compares the lengths first (K20).
            if self.opnds.length() != other.opnds.length() {
                return false;
            }
            foreach int i in 0 ..< other.opnds.length() {
                SemanticContext v = other.opnds[i];
                if !self.opnds[i].'equals(v) {
                    return false;
                }
            }
            return true;
        }
    }

    // <p>
    // The evaluation of predicates by o context is short-circuiting, but
    // unordered.</p>
    function evaluate(Recognizer parser, RuleContext? outerContext) returns boolean {
        foreach int i in 0 ..< self.opnds.length() {
            if self.opnds[i].evaluate(parser, outerContext) {
                return true;
            }
        }
        return false;
    }

    function evalPrecedence(Recognizer parser, RuleContext? outerContext) returns SemanticContext? {
        boolean differs = false;
        SemanticContext[] operands = [];
        foreach int i in 0 ..< self.opnds.length() {
            SemanticContext context = self.opnds[i];
            SemanticContext? evaluated = context.evalPrecedence(parser, outerContext);
            differs = differs || (evaluated !== context);
            if evaluated === SemanticContextNone {
                // The OR context is true if any element is true
                return SemanticContextNone;
            } else if evaluated !is () {
                // Reduce the result by Skipping false elements
                operands.push(evaluated);
            }
        }
        if !differs {
            return self;
        }
        if operands.length() == 0 {
            // all elements were false, so the OR context is false
            return ();
        }
        SemanticContext? result = ();

        foreach SemanticContext o in operands {
            if result is () {
                result = o;
            } else {
                result = semanticContextorContext(result, o);
            }
        }

        return result;
    }

    public function toString() returns string {
        string[] s = [];

        foreach SemanticContext o in self.opnds {
            s.push(o.toString());
        }

        // Java's Utils.join(opnds, "||") (K20).
        return string:'join("||", ...s);
    }
}

public function newOR(SemanticContext a, SemanticContext b) returns OR {

    JStore operands = newJStore(semctxEqInst, SemanticContextCollection, "NewOR() operands");
    if a is OR {
        foreach SemanticContext o in a.opnds {
            _ = operands.put(o);
        }
    } else {
        _ = operands.put(a);
    }

    if b is OR {
        foreach SemanticContext o in b.opnds {
            _ = operands.put(o);
        }
    } else {
        _ = operands.put(b);
    }
    PrecedencePredicate[] precedencePredicates = precedencePredicatefilterPrecedencePredicates(operands);
    if precedencePredicates.length() > 0 {
        // interested in the transition with the lowest precedence
        PrecedencePredicate? reduced = ();

        foreach PrecedencePredicate p in precedencePredicates {
            if reduced is () || p.precedence > reduced.precedence {
                reduced = p;
            }
        }

        _ = operands.put(reduced);
    }

    any[] vs = operands.values();

    SemanticContext[] opnds = [];
    foreach any v in vs {
        opnds.push(<SemanticContext>v);
    }

    OR o = new;
    o.opnds = opnds;

    return o;
}
