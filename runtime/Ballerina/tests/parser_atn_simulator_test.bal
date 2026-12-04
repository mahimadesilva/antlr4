import ballerina/test;

// D218: ParserATNSimulator.adaptivePredict against Java's. Expected values from
// experiments/ref/atn/p48/P48Check.java (local only), on the ATN of
// experiments/ref/atn/P48.g4: context sensitivity (s1, a, b, e), an ambiguity in the three
// prediction modes (s2, x), K125 (s3, c, f), left recursion with a precedence DFA (s4, g) and
// LL(2) with no viable alternative (s5). Tokens come from the lexer double, with their types
// mapped from their characters: $ @ * ; = themselves, P '+' (the double makes '+' a more()),
// other letters ID, digits INT.

final int[] p48ATN = [4, 1, 9, 90, 2, 0, 7, 0, 2, 1, 7, 1, 2, 2, 7, 2, 2, 3, 7, 3, 2, 4, 7, 4, 2, 5, 7, 5, 2, 6, 7, 6, 2, 7, 7, 7, 2, 8, 7, 8, 2, 9, 7, 9, 2, 10, 7, 10, 2, 11, 7, 11, 1, 0, 1, 0, 1, 0, 1, 0, 3, 0, 29, 8, 0, 1, 1, 1, 1, 1, 1, 1, 2, 1, 2, 1, 2, 1, 2, 1, 3, 1, 3, 3, 3, 40, 8, 3, 1, 4, 1, 4, 1, 4, 1, 4, 3, 4, 46, 8, 4, 1, 5, 1, 5, 1, 5, 1, 5, 3, 5, 52, 8, 5, 1, 6, 1, 6, 1, 7, 1, 7, 1, 7, 1, 7, 1, 7, 3, 7, 61, 8, 7, 1, 8, 1, 8, 1, 9, 1, 9, 1, 9, 1, 10, 1, 10, 1, 10, 3, 10, 71, 8, 10, 1, 10, 1, 10, 1, 10, 1, 10, 1, 10, 1, 10, 5, 10, 79, 8, 10, 10, 10, 12, 10, 82, 9, 10, 1, 11, 1, 11, 1, 11, 1, 11, 3, 11, 88, 8, 11, 1, 11, 0, 1, 20, 12, 0, 2, 4, 6, 8, 10, 12, 14, 16, 18, 20, 22, 0, 0, 87, 0, 28, 1, 0, 0, 0, 2, 30, 1, 0, 0, 0, 4, 33, 1, 0, 0, 0, 6, 39, 1, 0, 0, 0, 8, 45, 1, 0, 0, 0, 10, 51, 1, 0, 0, 0, 12, 53, 1, 0, 0, 0, 14, 60, 1, 0, 0, 0, 16, 62, 1, 0, 0, 0, 18, 64, 1, 0, 0, 0, 20, 70, 1, 0, 0, 0, 22, 87, 1, 0, 0, 0, 24, 25, 5, 1, 0, 0, 25, 29, 3, 2, 1, 0, 26, 27, 5, 2, 0, 0, 27, 29, 3, 4, 2, 0, 28, 24, 1, 0, 0, 0, 28, 26, 1, 0, 0, 0, 29, 1, 1, 0, 0, 0, 30, 31, 3, 6, 3, 0, 31, 32, 5, 7, 0, 0, 32, 3, 1, 0, 0, 0, 33, 34, 3, 6, 3, 0, 34, 35, 5, 8, 0, 0, 35, 36, 5, 7, 0, 0, 36, 5, 1, 0, 0, 0, 37, 40, 5, 8, 0, 0, 38, 40, 1, 0, 0, 0, 39, 37, 1, 0, 0, 0, 39, 38, 1, 0, 0, 0, 40, 7, 1, 0, 0, 0, 41, 42, 3, 10, 5, 0, 42, 43, 3, 10, 5, 0, 43, 46, 1, 0, 0, 0, 44, 46, 3, 10, 5, 0, 45, 41, 1, 0, 0, 0, 45, 44, 1, 0, 0, 0, 46, 9, 1, 0, 0, 0, 47, 52, 5, 2, 0, 0, 48, 49, 5, 7, 0, 0, 49, 52, 5, 2, 0, 0, 50, 52, 5, 7, 0, 0, 51, 47, 1, 0, 0, 0, 51, 48, 1, 0, 0, 0, 51, 50, 1, 0, 0, 0, 52, 11, 1, 0, 0, 0, 53, 54, 3, 14, 7, 0, 54, 13, 1, 0, 0, 0, 55, 56, 3, 16, 8, 0, 56, 57, 4, 7, 0, 1, 57, 58, 5, 7, 0, 0, 58, 61, 1, 0, 0, 0, 59, 61, 5, 7, 0, 0, 60, 55, 1, 0, 0, 0, 60, 59, 1, 0, 0, 0, 61, 15, 1, 0, 0, 0, 62, 63, 1, 0, 0, 0, 63, 17, 1, 0, 0, 0, 64, 65, 3, 20, 10, 0, 65, 66, 5, 0, 0, 1, 66, 19, 1, 0, 0, 0, 67, 68, 6, 10, -1, 0, 68, 71, 5, 8, 0, 0, 69, 71, 5, 7, 0, 0, 70, 67, 1, 0, 0, 0, 70, 69, 1, 0, 0, 0, 71, 80, 1, 0, 0, 0, 72, 73, 10, 4, 0, 0, 73, 74, 5, 3, 0, 0, 74, 79, 3, 20, 10, 5, 75, 76, 10, 3, 0, 0, 76, 77, 5, 4, 0, 0, 77, 79, 3, 20, 10, 4, 78, 72, 1, 0, 0, 0, 78, 75, 1, 0, 0, 0, 79, 82, 1, 0, 0, 0, 80, 78, 1, 0, 0, 0, 80, 81, 1, 0, 0, 0, 81, 21, 1, 0, 0, 0, 82, 80, 1, 0, 0, 0, 83, 84, 5, 7, 0, 0, 84, 88, 5, 5, 0, 0, 85, 86, 5, 7, 0, 0, 86, 88, 5, 6, 0, 0, 87, 83, 1, 0, 0, 0, 87, 85, 1, 0, 0, 0, 88, 23, 1, 0, 0, 0, 9, 28, 39, 45, 51, 60, 70, 78, 80, 87];

final string[] p48RuleNames = ["s1", "a", "b", "e", "s2", "x", "s3", "c", "f", "s4", "g", "s5"];
final string[] p48LiteralNames = ["", "'$'", "'@'", "'*'", "'+'", "';'", "'='", "", "", ""];
final string[] p48SymbolicNames = ["", "", "", "", "", "", "", "ID", "INT", "WS"];

function p48Type(int c) returns int {
    match c {
        36 => {
            return 1; // '$'
        }
        64 => {
            return 2; // '@'
        }
        42 => {
            return 3; // '*'
        }
        80 => {
            return 4; // 'P' for '+'
        }
        59 => {
            return 5; // ';'
        }
        61 => {
            return 6; // '='
        }
    }
    return c >= 48 && c <= 57 ? 8 : 7;
}

function p48DFAs(ATN atn) returns DFA[] {
    DFA[] dfas = [];
    foreach int i in 0 ..< atn.decisionToState.length() {
        dfas.push(newDFA(atn.getDecisionState(i), i));
    }
    return dfas;
}

function p48Parser(string text, ATN atn, DFA[] dfas, PredictionContextCache cache, string[] log) returns [BaseParser, CommonTokenStream] {
    CommonTokenStream s = tokenStream(text, 0);
    s.fill();
    foreach Token t in s.tokens {
        if t.getTokenType() != TokenEOF {
            CommonToken ct = <CommonToken>t;
            ct.base.tokenType = p48Type(t.getTokenType());
        }
    }
    BaseParser p = newBaseParser(());
    p.base.ruleNames = p48RuleNames;
    p.base.literalNames = p48LiteralNames;
    p.base.symbolicNames = p48SymbolicNames;
    p.base.grammarFileName = "P48.g4";
    p.setInputStream(s);
    p.interpreter = newParserATNSimulator(p, atn, dfas, cache);
    p.removeErrorListeners();
    p.addErrorListener(new RecordingListener("l", log));
    return [p, s];
}

// What P48Check's predict prints: the alt or the exception, the input's index and the
// listener's calls.
function p48Predict(BaseParser p, CommonTokenStream input, int skip, int decision, ParserRuleContext ctx, string[] log) returns string {
    foreach int i in 0 ..< skip {
        input.consume();
    }
    log.removeAll();
    p.setError(());
    int alt = (<ParserATNSimulator>p.interpreter).adaptivePredict(p, input, decision, ctx);
    string r = "alt " + alt.toString();
    RecognitionException? err = p.getError();
    if err is NoViableAltException {
        test:assertEquals(alt, ATNInvalidAltNumber);
        r = "NoViableAlt start=" + (<Token>err.startToken).getTokenIndex().toString() + " offending="
            + (<Token>err.getOffendingToken()).getTokenIndex().toString() + " configs="
            + (<ATNConfigSet>err.deadEndConfigs).configs.length().toString();
    } else {
        test:assertTrue(err is ());
    }
    return r + " index " + input.index().toString() + " log [" + string:'join(", ", ...log) + "]";
}

function p48Dfa(DFA dfa) returns string => re `\n`.replaceAll(dfa.toString(p48LiteralNames, p48SymbolicNames), "|");

// 1. SLL fails over to full LL and finds the context sensitivity; the DFA is shared by the
// parsers, as a generated parser's is.
@test:Config {}
function parserATNSimulatorFindsContextSensitivityAsJava() {
    ATN atn = newATNDeserializer(()).deserialize(p48ATN);
    DFA[] dfas = p48DFAs(atn);
    PredictionContextCache cache = newPredictionContextCache();
    string[] log = [];
    var [p, input] = p48Parser("$5x", atn, dfas, cache, log);
    BaseInterpreterRuleContext s1 = parserTestCtx((), -1, 0);
    test:assertEquals(p48Predict(p, input, 1, 1, parserTestCtx(parserTestCtx(s1, 25, 1), 30, 3), log),
            "alt 1 index 1 log [l.reportAttemptingFullContext(1,1,2,{1, 2},2), l.reportContextSensitivity(1,1,1,1,1)]");
    var [p2, input2] = p48Parser("@55x", atn, dfas, cache, log);
    BaseInterpreterRuleContext s1b = parserTestCtx((), -1, 0);
    test:assertEquals(p48Predict(p2, input2, 1, 1, parserTestCtx(parserTestCtx(s1b, 27, 2), 33, 3), log), "alt 1 index 1 log []");
    var [p3, input3] = p48Parser("$5x", atn, dfas, cache, log);
    BaseInterpreterRuleContext s1c = parserTestCtx((), -1, 0);
    test:assertEquals(p48Predict(p3, input3, 1, 1, parserTestCtx(parserTestCtx(s1c, 25, 1), 30, 3), log),
            "alt 1 index 1 log [l.reportAttemptingFullContext(1,1,2,{1, 2},2), l.reportContextSensitivity(1,1,1,1,1)]");
    test:assertEquals(p48Dfa(dfas[1]), "s0-INT->s1|s1-ID->:s2^=>1|s1-INT->:s3=>1|");
}

// 2. An ambiguity in LL, LL with exact ambiguity detection (K118) and SLL.
@test:Config {}
function parserATNSimulatorReportsAmbiguityAsJava() {
    ATN atn = newATNDeserializer(()).deserialize(p48ATN);
    PredictionContextCache cache = newPredictionContextCache();
    string[] log = [];
    string[][] expected = [
        ["alt 1 index 0 log [l.reportAttemptingFullContext(2,0,2,{1, 2},2), l.reportAmbiguity(2,0,1,false,{1, 2},5)]",
            "alt 3 index 0 log [l.reportAttemptingFullContext(3,0,2,{2, 3},2), l.reportContextSensitivity(3,0,2,3,1)]"],
        ["alt 1 index 0 log [l.reportAttemptingFullContext(2,0,2,{1, 2},2), l.reportAmbiguity(2,0,2,true,{1, 2},2)]",
            "alt 3 index 0 log [l.reportAttemptingFullContext(3,0,2,{2, 3},2), l.reportContextSensitivity(3,0,2,3,1)]"],
        ["alt 1 index 0 log []", "alt 2 index 0 log []"]
    ];
    int[] modes = [PredictionModeLL, PredictionModeLLExactAmbigDetection, PredictionModeSLL];
    foreach int m in 0 ..< modes.length() {
        DFA[] dfas = p48DFAs(atn);
        var [p, input] = p48Parser("a@", atn, dfas, cache, log);
        (<ParserATNSimulator>p.interpreter).setPredictionMode(modes[m]);
        BaseInterpreterRuleContext s2 = parserTestCtx((), -1, 4);
        test:assertEquals(p48Predict(p, input, 0, 2, s2, log), expected[m][0]);
        test:assertEquals(p48Predict(p, input, 0, 3, parserTestCtx(s2, 41, 5), log), expected[m][1]);
        test:assertEquals(p48Dfa(dfas[2]), "s0-ID->s1|s1-'@'->s2|s2-EOF->:s3^=>1|");
        test:assertEquals(p48Dfa(dfas[3]), "s0-ID->s1|s1-'@'->s2|s2-EOF->:s3^=>2|");
    }
}

// 3. K125: closure collects the context-dependent predicate after the call to the empty
// rule f, as Java's does (Go's iterative closure didn't). Java prints the second
// predicate, SemanticContext.Empty, as an object hash; Go and the port print {-1:-1}?.
@test:Config {}
function parserATNSimulatorFollowsJavaOnK125() {
    ATN atn = newATNDeserializer(()).deserialize(p48ATN);
    DFA[] dfas = p48DFAs(atn);
    string[] log = [];
    var [p, input] = p48Parser("x", atn, dfas, newPredictionContextCache(), log);
    test:assertEquals(p48Predict(p, input, 0, 4, parserTestCtx(parserTestCtx((), -1, 6), 53, 7), log),
            "alt 1 index 0 log [l.reportAttemptingFullContext(4,0,0,{1, 2},2), l.reportAmbiguity(4,0,0,false,{1, 2},2)]");
    test:assertEquals(p48Dfa(dfas[4]), "s0-ID->:s1^=>[({7:0}?, 1), ({-1:-1}?, 2)]|");
}

// 4. Left recursion: the primary block, the operator block (with precedence predicates)
// and the precedence DFA of the loop.
@test:Config {}
function parserATNSimulatorPredictsLeftRecursionAsJava() {
    ATN atn = newATNDeserializer(()).deserialize(p48ATN);
    DFA[] dfas = p48DFAs(atn);
    string[] log = [];
    var [p, input] = p48Parser("5P5*5", atn, dfas, newPredictionContextCache(), log);
    BaseInterpreterRuleContext g = parserTestCtx(parserTestCtx((), -1, 9), 64, 10);
    test:assertEquals(p48Predict(p, input, 0, 5, g, log), "alt 1 index 0 log []");
    test:assertEquals(p48Predict(p, input, 1, 7, g, log), "alt 1 index 1 log []");
    test:assertEquals(p48Predict(p, input, 0, 6, g, log), "alt 2 index 1 log []");
    test:assertEquals(p48Predict(p, input, 2, 7, g, log), "alt 1 index 3 log []");
    test:assertEquals(p48Predict(p, input, 0, 6, g, log), "alt 1 index 3 log []");
    test:assertEquals(p48Predict(p, input, 2, 7, g, log), "alt 2 index 5 log []");
    test:assertEquals(p48Dfa(dfas[5]), "s0-INT->:s1=>1|");
    test:assertEquals(p48Dfa(dfas[6]), "s0-'*'->:s2=>[({4>=prec}?, 1)]|s0-'+'->:s1=>[({3>=prec}?, 2)]|");
    test:assertEquals(p48Dfa(dfas[7]), "s0-EOF->:s3=>2|s0-'*'->:s2=>1|s0-'+'->:s1=>1|");
}

// 5. LL(2), and no viable alternative (the error is stored on the parser, Q3a).
@test:Config {}
function parserATNSimulatorReportsNoViableAltAsJava() {
    ATN atn = newATNDeserializer(()).deserialize(p48ATN);
    DFA[] dfas = p48DFAs(atn);
    PredictionContextCache cache = newPredictionContextCache();
    string[] log = [];
    string[] got = [];
    foreach string text in ["x;", "x=", "xx", "x", "x;"] {
        var [p, input] = p48Parser(text, atn, dfas, cache, log);
        got.push(p48Predict(p, input, 0, 8, parserTestCtx((), -1, 11), log));
    }
    test:assertEquals(got, [
        "alt 1 index 0 log []",
        "alt 2 index 0 log []",
        "NoViableAlt start=0 offending=1 configs=2 index 0 log []",
        "NoViableAlt start=0 offending=1 configs=2 index 0 log []",
        "alt 1 index 0 log []"
    ]);
    test:assertEquals(p48Dfa(dfas[8]), "s0-ID->s1|s1-';'->:s2=>1|s1-'='->:s3=>2|");
    // K25: Java's display names
    ParserATNSimulator sim = newParserATNSimulator(newBaseParser(()), atn, dfas, cache);
    BaseParser named = newBaseParser(());
    named.base.literalNames = p48LiteralNames;
    named.base.symbolicNames = p48SymbolicNames;
    ParserATNSimulator sim2 = newParserATNSimulator(named, atn, dfas, cache);
    test:assertEquals([sim2.getTokenName(TokenEOF), sim2.getTokenName(2), sim2.getTokenName(7), sim2.getTokenName(12), sim.getTokenName(2)],
            ["EOF", "'@'<2>", "ID<7>", "12", "2"]);
}

// 6. K128 (D223): execATNWithFullContext creates NoViableAltException before rewinding input,
// so offendingToken is the lookahead token at the failure position ('y', index 2), not startToken
// ('k', index 1). Grammar: nva_top : '$' nva_a | '@' nva_b | '%' nva_c ; nva_a : nva_e 'k' 'x' ;
// nva_b : nva_e 'k' 'y' ; nva_c : nva_e 'y' ; nva_e : 'k' | ;
// Also exercises K129 (D224): s_lr : e tail_lr EOF ; e : e '*' e | e '+' e | '(' e ')' | ID ;
// tail_lr : helper '!' ; helper : ;
final int[] k128K129ATN = [4, 1, 17, 179, 2, 0, 7, 0, 2, 1, 7, 1, 2, 2, 7, 2, 2, 3, 7, 3, 2, 4, 7, 4, 2, 5, 7, 5, 2, 6, 7, 6, 2, 7, 7, 7, 2, 8, 7, 8, 2, 9, 7, 9, 2, 10, 7, 10, 2, 11, 7, 11, 2, 12, 7, 12, 2, 13, 7, 13, 2, 14, 7, 14, 2, 15, 7, 15, 2, 16, 7, 16, 2, 17, 7, 17, 2, 18, 7, 18, 2, 19, 7, 19, 2, 20, 7, 20, 2, 21, 7, 21, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 3, 0, 51, 8, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 2, 1, 2, 1, 2, 1, 2, 1, 3, 1, 3, 1, 3, 1, 4, 1, 4, 3, 4, 66, 8, 4, 1, 5, 1, 5, 1, 5, 1, 5, 1, 6, 1, 6, 1, 6, 1, 6, 1, 6, 1, 6, 3, 6, 78, 8, 6, 1, 6, 1, 6, 1, 6, 1, 6, 1, 6, 1, 6, 5, 6, 86, 8, 6, 10, 6, 12, 6, 89, 9, 6, 1, 7, 1, 7, 1, 7, 1, 8, 1, 8, 1, 9, 1, 9, 1, 9, 1, 10, 1, 10, 1, 10, 1, 10, 1, 10, 1, 10, 1, 10, 1, 10, 1, 10, 1, 10, 1, 10, 1, 10, 1, 10, 5, 10, 112, 8, 10, 10, 10, 12, 10, 115, 9, 10, 1, 11, 1, 11, 1, 11, 1, 11, 3, 11, 121, 8, 11, 1, 12, 1, 12, 1, 12, 1, 13, 1, 13, 1, 13, 1, 13, 1, 14, 1, 14, 3, 14, 132, 8, 14, 1, 15, 1, 15, 1, 15, 1, 15, 3, 15, 138, 8, 15, 1, 16, 1, 16, 1, 16, 1, 16, 3, 16, 144, 8, 16, 1, 17, 1, 17, 1, 18, 1, 18, 1, 18, 1, 18, 1, 18, 3, 18, 153, 8, 18, 1, 19, 1, 19, 1, 19, 1, 19, 1, 19, 1, 19, 3, 19, 161, 8, 19, 1, 20, 1, 20, 1, 20, 1, 20, 1, 20, 1, 20, 5, 20, 169, 8, 20, 10, 20, 12, 20, 172, 9, 20, 1, 21, 1, 21, 1, 21, 1, 21, 1, 21, 1, 21, 0, 3, 12, 20, 40, 22, 0, 2, 4, 6, 8, 10, 12, 14, 16, 18, 20, 22, 24, 26, 28, 30, 32, 34, 36, 38, 40, 42, 0, 0, 172, 0, 50, 1, 0, 0, 0, 2, 52, 1, 0, 0, 0, 4, 56, 1, 0, 0, 0, 6, 60, 1, 0, 0, 0, 8, 65, 1, 0, 0, 0, 10, 67, 1, 0, 0, 0, 12, 77, 1, 0, 0, 0, 14, 90, 1, 0, 0, 0, 16, 93, 1, 0, 0, 0, 18, 95, 1, 0, 0, 0, 20, 98, 1, 0, 0, 0, 22, 120, 1, 0, 0, 0, 24, 122, 1, 0, 0, 0, 26, 125, 1, 0, 0, 0, 28, 131, 1, 0, 0, 0, 30, 137, 1, 0, 0, 0, 32, 143, 1, 0, 0, 0, 34, 145, 1, 0, 0, 0, 36, 152, 1, 0, 0, 0, 38, 160, 1, 0, 0, 0, 40, 162, 1, 0, 0, 0, 42, 173, 1, 0, 0, 0, 44, 45, 5, 1, 0, 0, 45, 51, 3, 2, 1, 0, 46, 47, 5, 2, 0, 0, 47, 51, 3, 4, 2, 0, 48, 49, 5, 3, 0, 0, 49, 51, 3, 6, 3, 0, 50, 44, 1, 0, 0, 0, 50, 46, 1, 0, 0, 0, 50, 48, 1, 0, 0, 0, 51, 1, 1, 0, 0, 0, 52, 53, 3, 8, 4, 0, 53, 54, 5, 4, 0, 0, 54, 55, 5, 5, 0, 0, 55, 3, 1, 0, 0, 0, 56, 57, 3, 8, 4, 0, 57, 58, 5, 4, 0, 0, 58, 59, 5, 6, 0, 0, 59, 5, 1, 0, 0, 0, 60, 61, 3, 8, 4, 0, 61, 62, 5, 6, 0, 0, 62, 7, 1, 0, 0, 0, 63, 66, 5, 4, 0, 0, 64, 66, 1, 0, 0, 0, 65, 63, 1, 0, 0, 0, 65, 64, 1, 0, 0, 0, 66, 9, 1, 0, 0, 0, 67, 68, 3, 12, 6, 0, 68, 69, 3, 14, 7, 0, 69, 70, 5, 0, 0, 1, 70, 11, 1, 0, 0, 0, 71, 72, 6, 6, -1, 0, 72, 73, 5, 9, 0, 0, 73, 74, 3, 12, 6, 0, 74, 75, 5, 10, 0, 0, 75, 78, 1, 0, 0, 0, 76, 78, 5, 15, 0, 0, 77, 71, 1, 0, 0, 0, 77, 76, 1, 0, 0, 0, 78, 87, 1, 0, 0, 0, 79, 80, 10, 4, 0, 0, 80, 81, 5, 7, 0, 0, 81, 86, 3, 12, 6, 5, 82, 83, 10, 3, 0, 0, 83, 84, 5, 8, 0, 0, 84, 86, 3, 12, 6, 4, 85, 79, 1, 0, 0, 0, 85, 82, 1, 0, 0, 0, 86, 89, 1, 0, 0, 0, 87, 85, 1, 0, 0, 0, 87, 88, 1, 0, 0, 0, 88, 13, 1, 0, 0, 0, 89, 87, 1, 0, 0, 0, 90, 91, 3, 16, 8, 0, 91, 92, 5, 11, 0, 0, 92, 15, 1, 0, 0, 0, 93, 94, 1, 0, 0, 0, 94, 17, 1, 0, 0, 0, 95, 96, 3, 20, 10, 0, 96, 97, 5, 0, 0, 1, 97, 19, 1, 0, 0, 0, 98, 99, 6, 10, -1, 0, 99, 100, 5, 15, 0, 0, 100, 113, 1, 0, 0, 0, 101, 102, 10, 3, 0, 0, 102, 103, 5, 7, 0, 0, 103, 104, 3, 20, 10, 0, 104, 105, 3, 16, 8, 0, 105, 112, 1, 0, 0, 0, 106, 107, 10, 2, 0, 0, 107, 108, 5, 8, 0, 0, 108, 109, 3, 20, 10, 0, 109, 110, 3, 16, 8, 0, 110, 112, 1, 0, 0, 0, 111, 101, 1, 0, 0, 0, 111, 106, 1, 0, 0, 0, 112, 115, 1, 0, 0, 0, 113, 111, 1, 0, 0, 0, 113, 114, 1, 0, 0, 0, 114, 21, 1, 0, 0, 0, 115, 113, 1, 0, 0, 0, 116, 117, 5, 1, 0, 0, 117, 121, 3, 24, 12, 0, 118, 119, 5, 2, 0, 0, 119, 121, 3, 26, 13, 0, 120, 116, 1, 0, 0, 0, 120, 118, 1, 0, 0, 0, 121, 23, 1, 0, 0, 0, 122, 123, 3, 28, 14, 0, 123, 124, 5, 15, 0, 0, 124, 25, 1, 0, 0, 0, 125, 126, 3, 28, 14, 0, 126, 127, 5, 16, 0, 0, 127, 128, 5, 15, 0, 0, 128, 27, 1, 0, 0, 0, 129, 132, 5, 16, 0, 0, 130, 132, 1, 0, 0, 0, 131, 129, 1, 0, 0, 0, 131, 130, 1, 0, 0, 0, 132, 29, 1, 0, 0, 0, 133, 134, 3, 32, 16, 0, 134, 135, 3, 32, 16, 0, 135, 138, 1, 0, 0, 0, 136, 138, 3, 32, 16, 0, 137, 133, 1, 0, 0, 0, 137, 136, 1, 0, 0, 0, 138, 31, 1, 0, 0, 0, 139, 144, 5, 2, 0, 0, 140, 141, 5, 15, 0, 0, 141, 144, 5, 2, 0, 0, 142, 144, 5, 15, 0, 0, 143, 139, 1, 0, 0, 0, 143, 140, 1, 0, 0, 0, 143, 142, 1, 0, 0, 0, 144, 33, 1, 0, 0, 0, 145, 146, 3, 36, 18, 0, 146, 35, 1, 0, 0, 0, 147, 148, 3, 16, 8, 0, 148, 149, 4, 18, 4, 1, 149, 150, 5, 15, 0, 0, 150, 153, 1, 0, 0, 0, 151, 153, 5, 15, 0, 0, 152, 147, 1, 0, 0, 0, 152, 151, 1, 0, 0, 0, 153, 37, 1, 0, 0, 0, 154, 155, 3, 40, 20, 0, 155, 156, 5, 12, 0, 0, 156, 161, 1, 0, 0, 0, 157, 158, 3, 40, 20, 0, 158, 159, 5, 13, 0, 0, 159, 161, 1, 0, 0, 0, 160, 154, 1, 0, 0, 0, 160, 157, 1, 0, 0, 0, 161, 39, 1, 0, 0, 0, 162, 163, 6, 20, -1, 0, 163, 164, 5, 15, 0, 0, 164, 170, 1, 0, 0, 0, 165, 166, 10, 1, 0, 0, 166, 167, 5, 8, 0, 0, 167, 169, 3, 40, 20, 2, 168, 165, 1, 0, 0, 0, 169, 172, 1, 0, 0, 0, 170, 168, 1, 0, 0, 0, 170, 171, 1, 0, 0, 0, 171, 41, 1, 0, 0, 0, 172, 170, 1, 0, 0, 0, 173, 174, 5, 15, 0, 0, 174, 175, 5, 14, 0, 0, 175, 176, 5, 16, 0, 0, 176, 177, 5, 12, 0, 0, 177, 43, 1, 0, 0, 0, 14, 50, 65, 77, 85, 87, 111, 113, 120, 131, 137, 143, 152, 160, 170];

@test:Config {}
function parserATNSimulatorFollowsJavaOnK128() {
    ATN atn = newATNDeserializer(()).deserialize(k128K129ATN);
    DFA[] dfas = p48DFAs(atn);
    CommonTokenStream s = tokenStream("$ky", 0);
    s.fill();
    // Map '$' -> 1, 'k' -> 4, 'y' -> 6
    int[] types = [1, 4, 6];
    foreach int i in 0 ..< types.length() {
        CommonToken ct = <CommonToken>s.tokens[i];
        ct.base.tokenType = types[i];
    }
    BaseParser p = newBaseParser(());
    p.base.ruleNames = ["nva_top", "nva_a", "nva_b", "nva_c", "nva_e"];
    p.base.literalNames = ["", "'$'", "'@'", "'%'", "'k'", "'x'", "'y'"];
    p.base.symbolicNames = ["", "", "", "", "", "", ""];
    p.setInputStream(s);
    p.interpreter = newParserATNSimulator(p, atn, dfas, newPredictionContextCache());
    string[] log = [];
    p.removeErrorListeners();
    p.addErrorListener(new RecordingListener("l", log));
    s.seek(1); // at 'k'
    BaseInterpreterRuleContext topCtx = parserTestCtx((), -1, 0);
    BaseInterpreterRuleContext aCtx = parserTestCtx(topCtx, 45, 1);
    BaseInterpreterRuleContext eCtx = parserTestCtx(aCtx, 52, 4);
    p.setParserRuleContext(eCtx);

    int alt = (<ParserATNSimulator>p.interpreter).adaptivePredict(p, s, 1, eCtx);
    test:assertEquals(alt, ATNInvalidAltNumber);
    test:assertEquals(s.index(), 1);
    RecognitionException? err = p.getError();
    test:assertTrue(err is NoViableAltException);
    NoViableAltException nva = <NoViableAltException>err;
    test:assertEquals((<Token>nva.startToken).getTokenIndex(), 1);
    // K128: offendingToken is 'y' (index 2), not rewound startToken 'k' (index 1)
    test:assertEquals((<Token>nva.getOffendingToken()).getTokenIndex(), 2);
    test:assertEquals((<Token>nva.getOffendingToken()).getText(), "y");
    p.getErrorHandler().reportError(p, nva);
    test:assertEquals(log[log.length() - 1], "l.syntaxError([@2,2:2='y',<6>,1:2],1,2,no viable alternative at input 'ky',e)");
}

// 7. K129 (D224): closureCheckingStopStateRecursive preserves precedenceFilterSuppressed
// when popping a return state out of a helper rule in a precedence DFA.
@test:Config {}
function parserATNSimulatorFollowsJavaOnK129() {
    ATN atn = newATNDeserializer(()).deserialize(k128K129ATN);
    DFA[] dfas = p48DFAs(atn);
    CommonTokenStream s = tokenStream("!", 0);
    s.fill();
    CommonToken bang = <CommonToken>s.tokens[0];
    bang.base.tokenType = 11; // '!'
    BaseParser p = newBaseParser(());
    p.setInputStream(s);
    p.interpreter = newParserATNSimulator(p, atn, dfas, newPredictionContextCache());
    BaseInterpreterRuleContext sLrCtx = parserTestCtx((), -1, 5);
    BaseInterpreterRuleContext eCtx = parserTestCtx(sLrCtx, 67, 6);
    p.enterRecursionRule(eCtx, 12, 6, 4);

    int alt = (<ParserATNSimulator>p.interpreter).adaptivePredict(p, s, 4, eCtx);
    test:assertEquals(alt, 2);
    DFAState? s0 = dfas[4].getPrecedenceStartState(4);
    test:assertTrue(s0 !is ());
    int suppressedCount = 0;
    boolean state91Suppressed = false;
    foreach ATNConfig c in (<DFAState>s0).configs.configs {
        if c.getPrecedenceFilterSuppressed() {
            suppressedCount += 1;
        }
        if (<ATNState>c.getState()).getStateNumber() == 91 {
            state91Suppressed = c.getPrecedenceFilterSuppressed();
        }
    }
    test:assertEquals(suppressedCount, 2);
    test:assertTrue(state91Suppressed);
}
