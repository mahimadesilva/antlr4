import ballerina/test;

// D216 (continued): the DefaultErrorStrategy paths that read the ATN through the
// simulator's ATN(), against experiments/ref/ErrorStrategyCheck.java, with the helpers of
// tests/error_strategy_test.bal.

// S1: a failed predicate.
@test:Config {}
function defaultErrorStrategyReportsFailedPredicateAsJava() {
    DefaultErrorStrategy d = newDefaultErrorStrategy();
    var [p, log] = esParser("x=;", d);
    p.setParserRuleContext(esContexts()[1]);
    _ = p.consume();
    _ = p.consume();
    p.setState(44);
    d.reportError(p, newFailedPredicateException(p, "true", ""));
    test:assertEquals(log, ["l.syntaxError([@2,2:2=';',<1>,1:2],1,2,rule stat failed predicate: {true}?,e)"]);
}

// S2: sync.
@test:Config {}
function defaultErrorStrategySyncsAsJava() {
    DefaultErrorStrategy d = newDefaultErrorStrategy();
    var [p, log] = esParser("x)x))x", d);
    ParserRuleContext[] c = esContexts();
    p.setParserRuleContext(c[1]);
    p.setState(35);
    // LA(1) can follow
    d.sync(p);
    test:assertEquals([log.length().toString(), esCurrent(p).getText()], ["0", "x"]);
    _ = p.consume();
    // single-token deletion at a block start
    d.sync(p);
    test:assertEquals(log, ["l.syntaxError([@1,1:1=')',<12>,1:1],1,1,extraneous input ')' expecting {';', 'if', '-', '(', '!', ID, INT},nil)"]);
    test:assertEquals([esCurrent(p).getText(), d.inErrorRecoveryMode(p).toString()], ["x", "false"]);
    log.removeAll();
    _ = p.consume();
    // no deletion: the parser's error is a mismatched input
    d.sync(p);
    RecognitionException? err = p.getError();
    test:assertTrue(err is InputMisMatchException);
    test:assertEquals([(<Token>(<RecognitionException>err).getOffendingToken()).getText(), (<InputMisMatchException>err).base.offendingState.toString()], [")", "35"]);
    d.reportError(p, <RecognitionException>err);
    test:assertEquals(log, ["l.syntaxError([@3,3:3=')',<12>,1:3],1,3,mismatched input ')' expecting {';', 'if', '-', '(', '!', ID, INT},e)"]);
    log.removeAll();
    p.setError(());
    d.reportMatch(p);
    // a loop back: report and consume until what follows the loop or the rule
    p.setParserRuleContext(c[0]);
    p.setState(13);
    d.sync(p);
    test:assertEquals(log, ["l.syntaxError([@3,3:3=')',<12>,1:3],1,3,extraneous input ')' expecting {<EOF>, ';', 'if', '-', '(', '!', ID, INT},nil)"]);
    test:assertEquals([esCurrent(p).getText(), esCurrent(p).getTokenIndex().toString()], ["x", "5"]);
    log.removeAll();
    d.reportMatch(p);
    _ = p.consume();
    _ = p.consume();
    test:assertEquals(esCurrent(p).getText(), "<EOF>");
    // in recovery mode, sync does nothing
    d.reportError(p, newInputMisMatchException(p));
    log.removeAll();
    d.sync(p);
    test:assertEquals([log.length().toString(), esCurrent(p).getText()], ["0", "<EOF>"]);
}

// K16: sync saves the context and state where the next tokens include epsilon, and
// recoverInline's exception expects what follows them; a later match of LA(1) forgets them.
@test:Config {}
function defaultErrorStrategyFollowsJavaOnK16() {
    DefaultErrorStrategy d = newDefaultErrorStrategy();
    var [p, log] = esParser("));))", d);
    ParserRuleContext[] c = esContexts();
    p.setParserRuleContext(c[1]);
    p.setState(33);
    d.sync(p);
    p.setState(23);
    test:assertTrue(d.recoverInline(p) is ());
    RecognitionException err = <RecognitionException>p.getError();
    test:assertEquals((<InputMisMatchException>err).base.offendingState, 33);
    d.reportError(p, err);
    test:assertEquals(log, ["l.syntaxError([@0,0:0=')',<12>,1:0],1,0,mismatched input ')' expecting {<EOF>, ';', 'if', '-', '(', '!', ID, INT},e)"]);
    log.removeAll();
    p.setError(());
    d.reportMatch(p);
    _ = p.consume();
    _ = p.consume();
    p.setState(34);
    d.sync(p);
    _ = p.consume();
    p.setState(23);
    _ = d.recoverInline(p);
    err = <RecognitionException>p.getError();
    test:assertEquals((<InputMisMatchException>err).base.offendingState, 23);
    d.reportError(p, err);
    test:assertEquals(log, ["l.syntaxError([@3,3:3=')',<12>,1:3],1,3,mismatched input ')' expecting ';',e)"]);
}

// S3: single-token insertion, with a literal name and (K8) a symbolic name only.
@test:Config {}
function defaultErrorStrategyInsertsAsJava() {
    DefaultErrorStrategy d = newDefaultErrorStrategy();
    var [p, log] = esParser("5", d);
    p.setParserRuleContext(esContexts()[1]);
    p.setState(21);
    Token? t = d.recoverInline(p);
    test:assertEquals([sprint(t), esCurrent(p).getTokenIndex().toString(), d.inErrorRecoveryMode(p).toString()],
            ["[@-1,-1:-1='<missing '='>',<2>,1:0]", "0", "true"]);
    test:assertEquals(log, ["l.syntaxError([@0,0:0='5',<16>,1:0],1,0,missing '=' at '5',nil)"]);

    DefaultErrorStrategy d2 = newDefaultErrorStrategy();
    var [p2, log2] = esParser("=", d2);
    p2.setParserRuleContext(esContexts()[1]);
    p2.setState(20);
    test:assertEquals(sprint(d2.recoverInline(p2)), "[@-1,-1:-1='<missing ID>',<15>,1:0]");
    test:assertEquals(log2, ["l.syntaxError([@0,0:0='=',<2>,1:0],1,0,missing ID at '=',nil)"]);
}

// S4: recover consumes until the recovery set, and one token more after a second error at
// the same index and state.
@test:Config {}
function defaultErrorStrategyRecoversAsJava() {
    DefaultErrorStrategy d = newDefaultErrorStrategy();
    var [p, _] = esParser("x=)))x;", d);
    p.setParserRuleContext(esContexts()[1]);
    _ = p.consume();
    _ = p.consume();
    int[] indexes = [];
    foreach int state in [22, 22, 23, 22] {
        p.setState(state);
        d.recover(p, newInputMisMatchException(p));
        indexes.push(esCurrent(p).getTokenIndex());
    }
    test:assertEquals(indexes, [5, 5, 5, 6]);
}

// S5: the recovery set; K53: a context with an invoking state and no parent ends the walk.
@test:Config {}
function defaultErrorStrategyRecoverySetAsJava() {
    DefaultErrorStrategy d = newDefaultErrorStrategy();
    var [p, _] = esParser("x", d);
    ParserRuleContext[] c = esContexts();
    p.setParserRuleContext(c[2]);
    test:assertEquals(d.getErrorRecoverySet(p).stringVerbose(esLiteralNames, esSymbolicNames, false), "{<EOF>, ';', 'if', '-', '(', '!', ID, INT}");
    p.setParserRuleContext(parserTestCtx((), 22, 2));
    test:assertEquals(d.getErrorRecoverySet(p).stringVerbose(esLiteralNames, esSymbolicNames, false), "';'");
    p.setParserRuleContext(c[0]);
    test:assertEquals(d.getErrorRecoverySet(p).stringVerbose(esLiteralNames, esSymbolicNames, false), "{}");
}
