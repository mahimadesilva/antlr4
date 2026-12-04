import ballerina/test;

// D216: DefaultErrorStrategy and BailErrorStrategy against Java's. Expected values from
// experiments/ref/ErrorStrategyCheck.java (local only), on the ATN of
// experiments/ref/atn/DParser.g4 (state numbers from experiments/ref/AtnDump.java), with
// tokens from the lexer double whose types and texts are mapped from their characters:
// x, y ID; 5 INT; ; = ( ) ! , * / ^ themselves; i 'if'; t 'then'; L 'else'; P '+'; M '-'.
// The tests that read the ATN through the simulator's ATN() (sync, single-token insertion,
// the recovery set, a failed predicate) come with parser_atn_simulator.go (file 48), whose
// stub panics there.

final string[] esLiteralNames = ["", "';'", "'='", "'if'", "'then'", "'else'", "'*'", "'/'", "'+'", "'-'", "'^'", "'('", "')'", "'!'", "','"];
final string[] esSymbolicNames = ["", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "ID", "INT", "WS"];

function esToken(int c) returns [int, string] {
    match c {
        120 => {
            return [15, "x"];
        }
        121 => {
            return [15, "y"];
        }
        53 => {
            return [16, "5"];
        }
        59 => {
            return [1, ";"];
        }
        61 => {
            return [2, "="];
        }
        105 => {
            return [3, "if"];
        }
        116 => {
            return [4, "then"];
        }
        76 => {
            return [5, "else"];
        }
        42 => {
            return [6, "*"];
        }
        47 => {
            return [7, "/"];
        }
        80 => {
            return [8, "+"];
        }
        77 => {
            return [9, "-"];
        }
        94 => {
            return [10, "^"];
        }
        40 => {
            return [11, "("];
        }
        41 => {
            return [12, ")"];
        }
        33 => {
            return [13, "!"];
        }
        44 => {
            return [14, ","];
        }
    }
    panic error("no token for " + c.toString());
}

function esParser(string text, ErrorStrategy strategy) returns [BaseParser, string[]] {
    CommonTokenStream s = tokenStream(text, 0);
    s.fill();
    foreach Token t in s.tokens {
        if t.getTokenType() != TokenEOF {
            var [ty, tx] = esToken(t.getTokenType());
            CommonToken ct = <CommonToken>t;
            ct.base.tokenType = ty;
            ct.setText(tx);
        }
    }
    BaseParser p = newBaseParser(());
    p.base.ruleNames = ["prog", "stat", "expr", "list", "other"];
    p.base.literalNames = esLiteralNames;
    p.base.symbolicNames = esSymbolicNames;
    p.base.grammarFileName = "DParser.g4";
    p.setInputStream(s);
    ParserATNSimulator interp = new;
    interp.base.atn = newATNDeserializer(()).deserialize(dParserATN);
    p.interpreter = interp;
    p.setErrorHandler(strategy);
    p.removeErrorListeners();
    string[] log = [];
    p.addErrorListener(new RecordingListener("l", log));
    return [p, log];
}

// prog, stat (invoked from state 10) and expr (invoked from state 22).
function esContexts() returns ParserRuleContext[] {
    BaseInterpreterRuleContext prog = parserTestCtx((), -1, 0);
    BaseInterpreterRuleContext stat = parserTestCtx(prog, 10, 1);
    BaseInterpreterRuleContext expr = parserTestCtx(stat, 22, 2);
    return [prog, stat, expr];
}

function esCurrent(BaseParser p) returns Token => <Token>p.getCurrentToken();

function esException(ParserRuleContext c) returns RecognitionException? => (<BaseInterpreterRuleContext>c).base.exception;

// S1: reportError for each kind of exception, and the recovery mode.
@test:Config {}
function defaultErrorStrategyReportsAsJava() {
    DefaultErrorStrategy d = newDefaultErrorStrategy();
    var [p, log] = esParser("x=;", d);
    ParserRuleContext[] c = esContexts();
    p.setParserRuleContext(c[1]);
    p.setState(22);
    Token x = esCurrent(p);
    _ = p.consume();
    _ = p.consume();
    TokenStream input = <TokenStream>p.getTokenStream();
    d.reportError(p, newNoViableAltException(p, input, x, esCurrent(p), (), c[1]));
    d.reportError(p, newNoViableAltException(p, input, x, esCurrent(p), (), c[1]));
    test:assertTrue(d.inErrorRecoveryMode(p));
    d.reportMatch(p);
    test:assertFalse(d.inErrorRecoveryMode(p));
    d.reportError(p, newInputMisMatchException(p));
    d.reportMatch(p);
    d.reportError(p, newNoViableAltException(p, input, input.get(3), esCurrent(p), (), c[1]));
    string semi = "[@2,2:2=';',<1>,1:2]";
    test:assertEquals(log, [
        "l.syntaxError(" + semi + ",1,2,no viable alternative at input 'x=;',e)",
        "l.syntaxError(" + semi + ",1,2,mismatched input ';' expecting {'-', '(', '!', ID, INT},e)",
        "l.syntaxError(" + semi + ",1,2,no viable alternative at input '<EOF>',e)"
    ]);
}

// K25, Q20: another kind of exception is reported with its message, after a line on stderr
// that names its class (Java prints the Java class name).
@test:Config {after: passFprintlnThrough}
function defaultErrorStrategyReportsOtherExceptions() {
    DefaultErrorStrategy d = newDefaultErrorStrategy();
    var [p, log] = esParser("x", d);
    p.setParserRuleContext(esContexts()[1]);
    BaseRecognitionException e = newBaseRecognitionException("custom", p, p.getInputStream(), p.getParserRuleContext());
    e.offendingToken = esCurrent(p);
    test:when(fprintlnMock).call("captureFprintln");
    consoleLines = [];
    d.reportError(p, e);
    test:assertEquals(consoleLines, ["stderr:unknown recognition error type: antlr4:BaseRecognitionException"]);
    test:assertEquals(log, ["l.syntaxError([@0,0:0='x',<15>,1:0],1,0,custom,e)"]);
}

// S3: recoverInline by single-token deletion, and the missing symbol at EOF.
@test:Config {}
function defaultErrorStrategyRecoversInlineAsJava() {
    DefaultErrorStrategy d = newDefaultErrorStrategy();
    var [p, log] = esParser(");", d);
    ParserRuleContext[] c = esContexts();
    p.setParserRuleContext(c[1]);
    p.setState(23);
    Token? t = d.recoverInline(p);
    test:assertEquals([sprint(t), esCurrent(p).getTokenIndex().toString(), d.inErrorRecoveryMode(p).toString()],
            ["[@1,1:1=';',<1>,1:1]", "2", "false"]);
    test:assertEquals(log, ["l.syntaxError([@0,0:0=')',<12>,1:0],1,0,extraneous input ')' expecting ';',nil)"]);

    // the lookback token gives the line and column at EOF
    DefaultErrorStrategy d2 = newDefaultErrorStrategy();
    var [p2, _] = esParser("x", d2);
    p2.setParserRuleContext(esContexts()[0]);
    _ = p2.consume();
    p2.setState(15);
    test:assertEquals(d2.getMissingSymbol(p2).toString(), "[@-1,-1:-1='<missing EOF>',<-1>,1:0]");
    p2.setState(53);
    test:assertEquals(d2.getMissingSymbol(p2).toString(), "[@-1,-1:-1='<missing '*'>',<6>,1:0]");
}

// S6: BailErrorStrategy (the parts that don't read the ATN through the simulator).
@test:Config {}
function bailErrorStrategyMatchesJava() {
    BailErrorStrategy b = newBailErrorStrategy();
    var [p, log] = esParser("x))", b);
    ParserRuleContext[] c = esContexts();
    p.setParserRuleContext(c[2]);
    p.setState(40);
    InputMisMatchException ime = newInputMisMatchException(p);
    b.recover(p, ime);
    // K3: Java's cause
    RecognitionException? err = p.getError();
    test:assertTrue(err is ParseCancellationException);
    test:assertTrue((<ParseCancellationException>err).getCause() === ime);
    test:assertTrue(esException(c[0]) === ime && esException(c[1]) === ime && esException(c[2]) === ime);
    p.setError(());
    _ = b.recoverInline(p);
    RecognitionException? cause = (<ParseCancellationException>p.getError()).getCause();
    test:assertTrue(cause is InputMisMatchException);
    test:assertEquals((<Token>(<RecognitionException>cause).getOffendingToken()).getText(), "x");
    test:assertTrue(esException(c[0]) === cause && esException(c[2]) === cause);
    p.setError(());
    b.sync(p);
    test:assertEquals([esCurrent(p).getText(), log.length().toString()], ["x", "0"]);
    test:assertFalse(p.hasError());
    b.reportError(p, newInputMisMatchException(p));
    test:assertEquals(log, ["l.syntaxError([@0,0:0='x',<15>,1:0],1,0,mismatched input 'x' expecting ')',e)"]);
    ErrorStrategy asStrategy = b;
    test:assertTrue(asStrategy is BailErrorStrategy);
}

// S7: the token display; K124 (Go kept): a token whose text is empty prints its type,
// where Java's prints ''.
@test:Config {}
function errorStrategyTokenDisplayAsJava() {
    DefaultErrorStrategy d = newDefaultErrorStrategy();
    TokenSourceCharStreamPair pair = new;
    CommonToken ws = newCommonToken(pair, 15, 0, -1, -1);
    ws.setText("a\tb\nc\rd");
    CommonToken empty = newCommonToken(pair, 15, 0, -1, -1);
    empty.setText("");
    test:assertEquals([d.getTokenErrorDisplay(()), d.getTokenErrorDisplay(ws), d.getTokenErrorDisplay(empty),
                d.getTokenErrorDisplay(newCommonToken(pair, TokenEOF, 0, -1, -1)), d.getTokenErrorDisplay(newCommonToken(pair, 16, 0, -1, -1))],
            ["<no token>", "'a\\tb\\nc\\rd'", "'<15>'", "'<EOF>'", "'<16>'"]);
}
