import ballerina/io;
import ballerina/test;

// D211: TraceListener against Java's Parser.TraceListener. Expected lines from
// experiments/ref/TraceCheck.java (local only), with the parsers of tests/parser_test.bal.

// What io:println received while capturePrintln is on.
string[] printedLines = [];

// The mock replaces io:println for every test in the package, so it passes calls through
// to the real function except inside traceListenerPrintsJavaText, and the `after` hook
// restores that even when the test fails.
@test:Mock {moduleName: "ballerina/io", functionName: "println"}
test:MockFunction printlnMock = new;

@test:BeforeSuite
function passPrintlnThrough() {
    test:when(printlnMock).callOriginal();
}

function capturePrintln(io:Printable... values) {
    string[] parts = [];
    foreach io:Printable v in values {
        parts.push(v is string ? v : "?");
    }
    printedLines.push(string:'join("", ...parts));
}

@test:Config {after: passPrintlnThrough}
function traceListenerPrintsJavaText() {
    test:when(printlnMock).call("capturePrintln");
    printedLines = [];
    ParserTestStrategy st = new;
    BaseParser p = parserFor("abc", st);
    p.setTrace(newTraceListener(p));
    BaseInterpreterRuleContext r = parserTestCtx((), -1, 0);
    p.enterRule(r, 1, 0);
    _ = p.'match(97);
    BaseInterpreterRuleContext s = parserTestCtx(r, 5, 1);
    p.enterRule(s, 6, 1);
    // an error node: visitErrorNode prints nothing
    st.recovering = true;
    _ = p.consume();
    st.recovering = false;
    _ = p.'match(99);
    p.exitRule();
    p.setTrace(());
    _ = p.'match(TokenEOF);
    p.exitRule();
    test:assertEquals(printedLines, [
        "enter   prog, LT(1)=a",
        "consume [@0,0:0='a',<97>,1:0] rule prog",
        "enter   stat, LT(1)=b",
        "consume [@2,2:2='c',<99>,1:2] rule stat",
        "exit    stat, LT(1)=<EOF>"
    ]);
    test:assertEquals(p.getParseListeners().length(), 0);
}
