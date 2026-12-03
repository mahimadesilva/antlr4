import ballerina/test;

@test:Config {}
function baseRecognizerStartsLikeJava() {
    BaseRecognizer rec = newBaseRecognizer();
    test:assertEquals(rec.getState(), -1);
    test:assertEquals(rec.listeners.length(), 1);
    test:assertTrue(rec.listeners[0] === ConsoleErrorListenerINSTANCE);
    test:assertTrue(rec.getRuleNames() is ());
    test:assertTrue(rec.getLiteralNames() is ());
    test:assertTrue(rec.getSymbolicNames() is ());
    test:assertFalse(rec.hasError());
    test:assertTrue(rec.sempred((), 0, 0));
    test:assertTrue(rec.precpred((), 0));

    rec.setState(7);
    test:assertEquals(rec.getState(), 7);
    rec.literalNames = ["", "'a'"];
    rec.symbolicNames = ["", "A"];
    rec.ruleNames = ["r"];
    test:assertEquals(rec.getLiteralNames(), ["", "'a'"]);
    // K89: Go's token names are the literal names
    test:assertEquals(rec.getTokenNames(), ["", "'a'"]);
    test:assertEquals(rec.getSymbolicNames(), ["", "A"]);
    test:assertEquals(rec.getRuleNames(), ["r"]);

    TestException e = new;
    rec.setError(e);
    test:assertTrue(rec.hasError());
    test:assertTrue(rec.getError() === e);
    rec.setError(());
    test:assertFalse(rec.hasError());
}

@test:Config {}
function recognizerListenersDispatchInOrder() {
    BaseRecognizer rec = newBaseRecognizer();
    rec.removeErrorListeners();
    string[] log = [];
    rec.addErrorListener(new RecordingListener("a", log));
    rec.addErrorListener(new RecordingListener("b", log));
    rec.getErrorListenerDispatch().syntaxError(new TestRecognizer(), (), 2, 3, "m", ());
    test:assertEquals(log, ["a.syntaxError(null,2,3,m,nil)", "b.syntaxError(null,2,3,m,nil)"]);

    rec.removeErrorListeners();
    log.removeAll();
    rec.getErrorListenerDispatch().syntaxError(new TestRecognizer(), (), 2, 3, "m", ());
    test:assertEquals(log.length(), 0);
}

@test:Config {}
function recognizerDisplaysMatchJava() {
    BaseRecognizer rec = newBaseRecognizer();
    test:assertEquals(rec.getTokenErrorDisplay(()), "<no token>");
    test:assertEquals(rec.getTokenErrorDisplay(textToken(5, "a\tb\nc\rd")), "'a\\tb\\nc\\rd'");
    // K91: Go's empty text stands for Java's null
    test:assertEquals(rec.getTokenErrorDisplay(textToken(TokenEOF, "")), "'<EOF>'");
    test:assertEquals(rec.getTokenErrorDisplay(textToken(5, "")), "'<5>'");

    CommonToken t = textToken(5, "x");
    t.base.line = 4;
    t.base.column = 9;
    BaseRecognitionException e = newBaseRecognitionException("", (), (), ());
    e.offendingToken = t;
    test:assertEquals(rec.getErrorHeader(e), "line 4:9");
}

@test:Config {}
function recognizerUnimplementedMethodsPanicLikeGo() {
    BaseRecognizer rec = newBaseRecognizer();
    // K88, K90: Go's panics kept
    error? r1 = trap rec.action((), 0, 0);
    test:assertEquals((<error>r1).message(), "action not implemented on Recognizer!");
    map<int>|error r2 = trap rec.getRuleIndexMap();
    test:assertEquals((<error>r2).message(), "Method not defined!");
    int|error r3 = trap rec.getTokenType("A");
    test:assertEquals((<error>r3).message(), "Method not defined!");
}
