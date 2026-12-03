import ballerina/test;

// A lexer simulator double: each match consumes one character and returns its code point
// as the token type. A space skips, '+' asks for more, 'e' sets an empty text override,
// 'h' goes to channel 1, and '#' or a tab fails with a LexerNoViableAltException (returned,
// Q3b); with failAtEOF, so does a match at EOF.
class FakeLexerSim {
    *ILexerATNSimulator;

    BaseLexer? lexer = ();
    int line = 1;
    int col = 0;
    int consumed = 0;
    int resets = 0;
    string[] modes = [];
    boolean failAtEOF = false;

    public function reset() {
        self.resets += 1;
        self.line = 1;
        self.col = 0;
    }

    public function sharedContextCache() returns PredictionContextCache? => ();

    public function ATN() returns ATN? => ();

    public function decisionToDFA() returns DFA[] => [];

    public function 'match(CharStream input, int mode) returns int|RecognitionException {
        self.modes.push(mode.toString());
        BaseLexer lexer = <BaseLexer>self.lexer;
        int c = input.LA(1);
        if c == TokenEOF {
            if self.failAtEOF {
                return newLexerNoViableAltException(lexer, input, input.index(), ());
            }
            return TokenEOF;
        }
        if c == 35 || c == 9 { // '#', '\t'
            return newLexerNoViableAltException(lexer, input, input.index(), ());
        }
        input.consume();
        self.col += 1;
        if c == 32 { // ' '
            lexer.skip();
        } else if c == 43 { // '+'
            lexer.more();
        } else if c == 101 { // 'e'
            lexer.setText("");
        } else if c == 104 { // 'h'
            lexer.setChannel(1);
        }
        return c;
    }

    public function getCharPositionInLine() returns int => self.col;

    public function getLine() returns int => self.line;

    public function getText(CharStream input) returns string
        => input.getText((<BaseLexer>self.lexer).tokenStartCharIndex, input.index() - 1);

    public function consume(CharStream input) {
        input.consume();
        self.col += 1;
        self.consumed += 1;
    }
}

function fakeLexer(string text) returns [BaseLexer, FakeLexerSim, InputStream] {
    InputStream input = newInputStream(text);
    BaseLexer lexer = newBaseLexer(input);
    FakeLexerSim sim = new;
    sim.lexer = lexer;
    lexer.interpreter = sim;
    return [lexer, sim, input];
}

@test:Config {}
function lexerTokensMatchJava() {
    var [lexer, sim, _] = fakeLexer("a +\tc");
    lexer.removeErrorListeners();
    string[] log = [];
    lexer.addErrorListener(new RecordingListener("l", log));

    test:assertEquals(lexer.nextToken().toString(), "[@-1,0:0='a',<97>,1:0]");
    // the space is skipped, '+' asks for more, the tab fails and is consumed by the
    // simulator, and the error text is escaped as in Java (K23)
    test:assertEquals(lexer.nextToken().toString(), "[@-1,4:4='c',<99>,1:4]");
    test:assertEquals(log, ["l.syntaxError(null,1,2,token recognition error at: '+\\t',e)"]);
    test:assertEquals(sim.consumed, 1);
    // K23: Java's null text gives the EOF token's own text
    test:assertEquals(lexer.nextToken().toString(), "[@-1,5:4='<EOF>',<-1>,1:5]");
    test:assertEquals(lexer.nextToken().toString(), "[@-1,5:4='<EOF>',<-1>,1:5]");

    lexer.reset();
    test:assertEquals(sim.resets, 1);
    test:assertEquals(lexer.getAllTokens().map(t => t.getText()), ["a", "c"]);
}

@test:Config {}
function lexerTextOverrideMatchesJava() {
    var [lexer, _, _] = fakeLexer("ae");
    Token a = lexer.nextToken();
    test:assertEquals(a.getText(), "a");
    // K23: an empty override is kept, as Java's non-null ""
    Token e = lexer.nextToken();
    test:assertEquals(e.getText(), "");
    test:assertEquals(lexer.getText(), "");

    var [l2, _, input2] = fakeLexer("xy");
    l2.tokenStartCharIndex = 0;
    input2.consume();
    test:assertEquals(l2.getText(), "x");
    l2.setText("T");
    test:assertEquals(l2.getText(), "T");
    test:assertEquals(l2.emit().getText(), "T");
}

@test:Config {}
function lexerModesMatchJava() {
    var [lexer, sim, _] = fakeLexer("ab");
    lexer.pushMode(2);
    lexer.pushMode(3);
    test:assertEquals(lexer.mode, 3);
    _ = lexer.nextToken();
    test:assertEquals(sim.modes, ["3"]);
    test:assertEquals(lexer.popMode(), 2);
    test:assertEquals(lexer.popMode(), 0);
    int|error r = trap lexer.popMode();
    test:assertEquals((<error>r).message(), "Empty Stack");
    lexer.setMode(4);
    lexer.pushMode(1);
    lexer.reset();
    test:assertEquals(lexer.mode, LexerDefaultMode);
    test:assertEquals(lexer.modeStack.length(), 0);
}

@test:Config {}
function lexerDisplaysAndSourceMatchJava() {
    var [lexer, sim, input] = fakeLexer("xy");
    test:assertEquals(lexer.getErrorDisplay("a\n\t\r\u{1F600}"), "a\\n\\t\\r\u{1F600}");
    test:assertEquals(lexer.getCharErrorDisplay(TokenEOF), "'<EOF>'");
    test:assertEquals(lexer.getCharErrorDisplay(0x1F600), "'\u{1F600}'");
    // K23: Java's input source name, not the grammar file name
    lexer.base.grammarFileName = "T.g4";
    test:assertEquals(lexer.getSourceName(), input.getSourceName());
    test:assertTrue(lexer.getInputStream() === input);
    test:assertTrue(lexer.getTokenFactory() === CommonTokenFactoryDEFAULT);

    // K94: another exception is consumed from the input, not by the simulator
    lexer.recover(newBaseRecognitionException("", (), (), ()));
    test:assertEquals(input.index(), 1);
    test:assertEquals(sim.consumed, 0);
    lexer.recover(newLexerNoViableAltException(lexer, input, 1, ()));
    test:assertEquals(input.index(), 2);
    test:assertEquals(sim.consumed, 1);
    // at EOF nothing is consumed
    lexer.recover(newLexerNoViableAltException(lexer, input, 2, ()));
    test:assertEquals(sim.consumed, 1);

    InputStream other = newInputStream("z");
    lexer.setInputStream(other);
    test:assertEquals(sim.resets, 1);
    test:assertTrue(lexer.getInputStream() === other);
    test:assertTrue((<TokenSourceCharStreamPair>lexer.getTokenSourceCharStreamPair()).charStream === other);
    test:assertEquals(lexer.nextToken().getText(), "z");

    BaseLexer noInput = newBaseLexer(());
    Token|error t = trap noInput.nextToken();
    test:assertEquals((<error>t).message(), "NextToken requires a non-nil input stream.");
}

// Expected values from experiments/ref/LexerEdgeCheck.java (Java's Lexer over the same fake).
@test:Config {}
function lexerEdgeCasesMatchJava() {
    // an error at EOF inside a more sequence: reported, nothing consumed, then EOF
    var [l1, sim1, _] = fakeLexer("+");
    sim1.failAtEOF = true;
    l1.removeErrorListeners();
    string[] log = [];
    l1.addErrorListener(new RecordingListener("l", log));
    test:assertEquals(l1.nextToken().toString(), "[@-1,1:0='<EOF>',<-1>,1:1]");
    test:assertEquals(log, ["l.syntaxError(null,1,0,token recognition error at: '+',e)"]);
    test:assertTrue(l1.hitEOF);
    test:assertEquals(sim1.consumed, 0);

    // more followed by skip starts the token again after the skipped text
    var [l2, _, _] = fakeLexer("+ a");
    test:assertEquals(l2.nextToken().toString(), "[@-1,2:2='a',<97>,1:2]");

    // getAllTokens recovers from an error on the first token
    var [l3, _, _] = fakeLexer("#a");
    l3.removeErrorListeners();
    test:assertEquals(l3.getAllTokens().map(t => t.getText()), ["a"]);

    // emitEOF right after setInputStream uses the new input
    var [l4, _, _] = fakeLexer("xy");
    l4.setInputStream(newInputStream("z"));
    Token eof = l4.emitEOF();
    test:assertEquals(eof.toString(), "[@-1,0:-1='',<-1>,1:0]");
    test:assertEquals(eof.getText(), "");
}
