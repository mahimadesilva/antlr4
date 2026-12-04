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
    BaseRecognitionException baseErr = newBaseRecognitionException("", (), (), ());
    LexerNoViableAltException lexErr = newLexerNoViableAltException((), newInputStream("a"), 0, set);
    LexerActionExecutor executor = newLexerActionExecutor([LexerSkipActionINSTANCE]);

    // Static subtyping: these lines don't compile once E40 strikes.
    Collectable c1 = pc;
    Collectable c2 = cfg;
    Collectable c3 = set;
    Collectable c4 = ds;
    Collectable c5 = executor;
    ATNState s1 = startState;
    ATNState s2 = stopState;
    TerminalNode t1 = terminal;
    ErrorNode t2 = errorNode;
    RecognitionException r1 = baseErr;
    RecognitionException r2 = lexErr;

    // Dynamic subtyping.
    any[] values = [c1, c2, c3, c4, c5];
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
    any a5 = r1;
    any a6 = r2;
    test:assertTrue(a5 is RecognitionException);
    test:assertTrue(a6 is RecognitionException);
}

// Added after review E40-file38 (step 6): one class from each family that includes an
// object type, so the next E40 case is caught here rather than by an unrelated test
// (D125). BaseATNSimulator broke in file 38's first draft (E50).
@test:Config {}
function e40FamiliesKeepTheirObjectTypes() {
    BaseATNSimulator sim = new;
    IATNSimulator i1 = sim;
    BasicBlockStartState bbs = newBasicBlockStartState();
    BlockStartState i2 = bbs;
    DecisionState i3 = bbs;
    StarLoopEntryState sle = newStarLoopEntryState();
    DecisionState i4 = sle;
    ATNState i5 = newBasicState();
    ATNState i6 = newBlockEndState();
    ATNState i7 = newLoopEndState();
    var [lexer, _, _] = fakeLexer("a");
    Lexer i8 = lexer;
    TokenSource i9 = lexer;
    Recognizer i10 = lexer;
    LexerAction i11 = LexerSkipActionINSTANCE;
    LexerAction i12 = newLexerTypeAction(1);
    LexerAction i13 = newLexerCustomAction(0, 0);
    LexerAction i14 = newLexerIndexedCustomAction(0, newLexerCustomAction(0, 0));
    ErrorListener i15 = newDefaultErrorListener();
    ErrorListener i16 = ConsoleErrorListenerINSTANCE;
    ErrorListener i17 = newProxyErrorListener([]);
    ParserRuleContext i18 = newBaseParserRuleContext((), -1);
    Token i19 = lexer.emitEOF();
    CharStream i20 = newInputStream("a");
    TokenFactory i21 = CommonTokenFactoryDEFAULT;
    Transition i22 = newAtomTransition(newBasicState(), 1);
    SemanticContext i23 = newPredicate(0, 0, false);
    LexerATNSimulator lsim = newLexerATNSimulator((), (), [], ());
    ILexerATNSimulator i24 = lsim;
    IATNSimulator i25 = lsim;
    // Added after review R-38to40-3: files 39 and 25.
    CommonTokenStream cts = newCommonTokenStream(lexer, 0);
    TokenStream i26 = cts;
    IntStream i27 = cts;
    ObjEqComparator oeq = new;
    Comparator i28 = oeq;
    // File 41 (review R-38to40, judgment call d; InsertAfterOp added).
    BaseRewriteOperation bro = new;
    RewriteOperation i29 = bro;
    RewriteOperation i30 = newInsertBeforeOp(0, "", cts);
    RewriteOperation i31 = newInsertAfterOp(0, "", cts);
    RewriteOperation i32 = newReplaceOp(0, 0, "", cts);
    // File 43 (review R-38to40, judgment call d).
    BaseParser bp = newBaseParser(());
    Parser i33 = bp;
    Recognizer i34 = bp;
    // File 44 (review R-38to40, judgment call d).
    ErrorListener i35 = newDiagnosticErrorListener(true);
    // File 46 (review R-38to40, judgment call d).
    ParseTreeListener i36 = newTraceListener(bp);
    // File 47 (review R-38to40, judgment call d).
    ErrorStrategy i37 = newDefaultErrorStrategy();
    ErrorStrategy i38 = newBailErrorStrategy();
    // File 48 (review R-31to32, judgment call a).
    IATNSimulator i39 = newParserATNSimulator((), (), [], ());

    any[] values = [i1, i2, i3, i4, i5, i6, i7, i8, i9, i10, i11, i12, i13, i14, i15, i16, i17, i18, i19, i20, i21, i22, i23, i24, i25, i26, i27, i28,
        i29, i30, i31, i32, i33, i34, i35, i36, i37, i38, i39];
    test:assertTrue(values[0] is IATNSimulator);
    test:assertTrue(values[1] is BlockStartState && values[2] is DecisionState && values[3] is DecisionState);
    test:assertTrue(values[4] is ATNState && values[5] is ATNState && values[6] is ATNState);
    test:assertTrue(values[7] is Lexer && values[8] is TokenSource && values[9] is Recognizer);
    test:assertTrue(values[10] is LexerAction && values[11] is LexerAction && values[12] is LexerAction && values[13] is LexerAction);
    test:assertTrue(values[14] is ErrorListener && values[15] is ErrorListener && values[16] is ErrorListener);
    test:assertTrue(values[17] is ParserRuleContext && values[18] is Token && values[19] is CharStream);
    test:assertTrue(values[20] is TokenFactory && values[21] is Transition && values[22] is SemanticContext);
    test:assertTrue(values[23] is ILexerATNSimulator && values[24] is IATNSimulator);
    test:assertTrue(values[25] is TokenStream && values[26] is IntStream && values[27] is Comparator);
    test:assertTrue(values[28] is RewriteOperation && values[29] is RewriteOperation && values[30] is RewriteOperation && values[31] is RewriteOperation);
    // the three type-tested operations are distinct (D193)
    test:assertTrue(values[29] is InsertBeforeOp && values[29] !is InsertAfterOp && values[30] is InsertAfterOp && values[30] !is InsertBeforeOp);
    test:assertTrue(values[31] is ReplaceOp && values[29] !is ReplaceOp);
    test:assertTrue(values[32] is Parser && values[33] is Recognizer);
    test:assertTrue(values[34] is ErrorListener);
    test:assertTrue(values[35] is ParseTreeListener && values[35] is TraceListener);
    test:assertTrue(values[36] is ErrorStrategy && values[37] is ErrorStrategy);
    test:assertTrue(values[38] is IATNSimulator && values[38] is ParserATNSimulator);
}
