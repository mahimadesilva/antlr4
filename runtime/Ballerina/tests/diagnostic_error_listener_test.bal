import ballerina/test;

// D206: DiagnosticErrorListener against Java's. Expected messages from
// experiments/ref/DiagnosticCheck.java (local only), on the ATN of
// experiments/ref/atn/DParser.g4 (decision 1 is in rule 1, stat; decision 4 in rule 2, expr),
// with the parsers of tests/parser_test.bal.
@test:Config {}
function diagnosticErrorListenerMatchesJava() {
    BaseParser p = parserFor("abcd", new);
    p.removeErrorListeners();
    string[] log = [];
    p.addErrorListener(new RecordingListener("l", log));
    ATN atn = <ATN>p.getATN();
    DFA dfa1 = newDFA(atn.getDecisionState(1), 1);
    DFA dfa4 = newDFA(atn.getDecisionState(4), 4);
    ATNConfigSet configs = newATNConfigSet(false);
    _ = configs.add(newATNConfig6(<ATNState>atn.states[1], 3, BasePredictionContextEMPTY), ());
    _ = configs.add(newATNConfig6(<ATNState>atn.states[2], 1, BasePredictionContextEMPTY), ());
    BitSet alts = newBitSet();
    alts.add(1);
    alts.add(2);

    DiagnosticErrorListener exact = newDiagnosticErrorListener(true);
    DiagnosticErrorListener all = newDiagnosticErrorListener(false);
    exact.reportAmbiguity(p, dfa1, 0, 1, false, alts, configs);
    exact.reportAmbiguity(p, dfa1, 0, 1, true, alts, configs);
    all.reportAmbiguity(p, dfa4, 1, 3, false, (), configs);
    all.reportAttemptingFullContext(p, dfa1, 2, 2, alts, configs);
    p.setParserRuleContext(parserTestCtx((), -1, 0));
    _ = p.consume();
    all.reportContextSensitivity(p, dfa4, 0, 3, 2, configs);
    exact.syntaxError(p, (), 1, 1, "x", ());
    // a rule index past the rule names, and an empty rule name (Java's null or empty)
    p.base.ruleNames = ["prog", ""];
    all.reportAttemptingFullContext(p, dfa1, 0, 0, alts, configs);
    all.reportAttemptingFullContext(p, dfa4, 0, 0, alts, configs);
    string tokA = "[@0,0:0='a',<97>,1:0]";
    string tokB = "[@1,1:1='b',<98>,1:1]";
    test:assertEquals(log, [
        "l.syntaxError(" + tokA + ",1,0,reportAmbiguity d=1 (stat): ambigAlts={1, 2}, input='ab',nil)",
        "l.syntaxError(" + tokA + ",1,0,reportAmbiguity d=4 (expr): ambigAlts={1, 3}, input='bcd',nil)",
        "l.syntaxError(" + tokA + ",1,0,reportAttemptingFullContext d=1 (stat), input='c',nil)",
        "l.syntaxError(" + tokB + ",1,1,reportContextSensitivity d=4 (expr), input='abcd',nil)",
        "l.syntaxError(" + tokB + ",1,1,reportAttemptingFullContext d=1, input='a',nil)",
        "l.syntaxError(" + tokB + ",1,1,reportAttemptingFullContext d=4, input='a',nil)"
    ]);
    ErrorListener asListener = all;
    test:assertTrue(asListener is DiagnosticErrorListener);
}
