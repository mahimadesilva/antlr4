// Guards against the E40 type-checker problem (PORTING.md E40, E46, D125): classes that
// lose their object-type subtyping when another file's class, one that includes an object
// type naming them in its method signatures, is resolved before them. The static
// assignments fail to compile, and the `is` tests fail at run time, if a file added later
// sorts or resolves in the wrong place.

import ballerina/test;

@test:Config {}
function e40ClassesKeepTheirObjectTypes() {
    PredictionContext pc = singletonBasePredictionContextCreate(BasePredictionContextEMPTY, 5);
    ATNConfig cfg = newATNConfig6(newBasicState(), 1, pc);
    ATNConfigSet set = newATNConfigSet(false);
    DFAState ds = newDFAState(1, set);
    RuleStartState startState = newRuleStartState();
    RuleStopState stopState = newRuleStopState();
    TerminalNodeImpl terminal = newTerminalNodeImpl(());
    ErrorNodeImpl errorNode = newErrorNodeImpl(());

    // Static subtyping: these lines don't compile once E40 strikes.
    Collectable c1 = pc;
    Collectable c2 = cfg;
    Collectable c3 = set;
    Collectable c4 = ds;
    ATNState s1 = startState;
    ATNState s2 = stopState;
    TerminalNode t1 = terminal;
    ErrorNode t2 = errorNode;

    // Dynamic subtyping.
    any[] values = [c1, c2, c3, c4];
    foreach any v in values {
        test:assertTrue(v is Collectable);
    }
    any a1 = s1;
    any a2 = s2;
    any a3 = t1;
    any a4 = t2;
    test:assertTrue(a1 is ATNState);
    test:assertTrue(a2 is ATNState);
    test:assertTrue(a3 is TerminalNode);
    test:assertTrue(a4 is ErrorNode);
}
