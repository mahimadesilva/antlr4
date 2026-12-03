// Copyright (c) 2012-2022 The ANTLR Project. All rights reserved.
// Use of this file is governed by the BSD 3-clause license that
// can be found in the LICENSE.txt file in the project root.

import ballerina/io;

public type Recognizer object {
    public function getLiteralNames() returns string[]?;
    public function getSymbolicNames() returns string[]?;
    public function getRuleNames() returns string[]?;

    public function sempred(RuleContext? _localctx, int ruleIndex, int actionIndex) returns boolean;
    public function precpred(RuleContext? localctx, int precedence) returns boolean;

    public function getState() returns int;
    public function setState(int v);
    public function action(RuleContext? _localctx, int ruleIndex, int actionIndex);
    public function addErrorListener(ErrorListener 'listener);
    public function removeErrorListeners();
    public function getATN() returns ATN?;
    public function getErrorListenerDispatch() returns ErrorListener;
    public function hasError() returns boolean;
    public function getError() returns RecognitionException?;
    public function setError(RecognitionException? err);
};

public class BaseRecognizer {
    ErrorListener[] listeners = [];
    int state = 0;

    public string[]? ruleNames = ();
    public string[]? literalNames = ();
    public string[]? symbolicNames = ();
    public string grammarFileName = "";
    public RecognitionException? synErr = ();

    function checkVersion(string toolVersion) {
        string runtimeVersion = "4.13.2";
        if runtimeVersion != toolVersion {
            io:println("ANTLR runtime and generated code versions disagree: " + runtimeVersion + "!=" + toolVersion);
        }
    }

    public function setError(RecognitionException? err) {
        self.synErr = err;
    }

    public function hasError() returns boolean {
        return self.synErr !is ();
    }

    public function getError() returns RecognitionException? {
        return self.synErr;
    }

    // K88: Go's panic kept (Java's action does nothing)
    public function action(RuleContext? _p1, int _p2, int _p3) {
        panic error("action not implemented on Recognizer!");
    }

    public function addErrorListener(ErrorListener 'listener) {
        self.listeners.push('listener);
    }

    public function removeErrorListeners() {
        self.listeners = [];
    }

    public function getRuleNames() returns string[]? {
        return self.ruleNames;
    }

    // K89: Go's literal names kept
    public function getTokenNames() returns string[]? {
        return self.literalNames;
    }

    public function getSymbolicNames() returns string[]? {
        return self.symbolicNames;
    }

    public function getLiteralNames() returns string[]? {
        return self.literalNames;
    }

    public function getState() returns int {
        return self.state;
    }

    public function setState(int v) {
        self.state = v;
    }

    //func (b *Recognizer) GetTokenTypeMap() {
    //    var tokenNames = b.GetTokenNames()
    //    if (tokenNames==nil) {
    //        panic("The current recognizer does not provide a list of token names.")
    //    }
    //    var result = tokenTypeMapCache[tokenNames]
    //    if(result==nil) {
    //        result = tokenNames.reduce(function(o, k, i) { o[k] = i })
    //        result.EOF = TokenEOF
    //        tokenTypeMapCache[tokenNames] = result
    //    }
    //    return result
    //}

    // GetRuleIndexMap Get a map from rule names to rule indexes.
    //
    // Used for XPath and tree pattern compilation.
    //
    // TODO: JI This is not yet implemented in the Go runtime. Maybe not needed.
    // K90: Go's panic kept
    public function getRuleIndexMap() returns map<int> {

        panic error("Method not defined!");
        //    var ruleNames = b.GetRuleNames()
        //    if (ruleNames==nil) {
        //        panic("The current recognizer does not provide a list of rule names.")
        //    }
        //
        //    var result = ruleIndexMapCache[ruleNames]
        //    if(result==nil) {
        //        result = ruleNames.reduce(function(o, k, i) { o[k] = i })
        //        ruleIndexMapCache[ruleNames] = result
        //    }
        //    return result
    }

    // GetTokenType get the token type based upon its name
    // K90: Go's panic kept
    public function getTokenType(string _p1) returns int {
        panic error("Method not defined!");
        //    var ttype = b.GetTokenTypeMap()[tokenName]
        //    if (ttype !=nil) {
        //        return ttype
        //    } else {
        //        return TokenInvalidType
        //    }
    }

    //func (b *Recognizer) GetTokenTypeMap() map[string]int {
    //    Vocabulary vocabulary = getVocabulary()
    //
    //    Synchronized (tokenTypeMapCache) {
    //        Map<String, Integer> result = tokenTypeMapCache.Get(vocabulary)
    //        if (result == null) {
    //            result = new HashMap<String, Integer>()
    //            for (int i = 0; i < GetATN().maxTokenType; i++) {
    //                String literalName = vocabulary.getLiteralName(i)
    //                if (literalName != null) {
    //                    result.put(literalName, i)
    //                }
    //
    //                String symbolicName = vocabulary.GetSymbolicName(i)
    //                if (symbolicName != null) {
    //                    result.put(symbolicName, i)
    //                }
    //            }
    //
    //            result.put("EOF", Token.EOF)
    //            result = Collections.unmodifiableMap(result)
    //            tokenTypeMapCache.put(vocabulary, result)
    //        }
    //
    //        return result
    //    }
    //}

    // GetErrorHeader returns the error header, normally line/character position information.
    //
    // Can be overridden in sub structs embedding BaseRecognizer.
    public function getErrorHeader(RecognitionException e) returns string {
        int line = (<Token>e.getOffendingToken()).getLine();
        int column = (<Token>e.getOffendingToken()).getColumn();
        return "line " + line.toString() + ":" + column.toString();
    }

    // GetTokenErrorDisplay shows how a token should be displayed in an error message.
    //
    // The default is to display just the text, but during development you might
    // want to have a lot of information spit out.  Override in that case
    // to use t.String() (which, for CommonToken, dumps everything about
    // the token). This is better than forcing you to override a method in
    // your token objects because you don't have to go modify your lexer
    // so that it creates a NewJava type.
    //
    // Deprecated: This method is not called by the ANTLR 4 Runtime. Specific
    // implementations of [ANTLRErrorStrategy] may provide a similar
    // feature when necessary. For example, see [DefaultErrorStrategy].GetTokenErrorDisplay()
    // K91: Go's empty-text test kept
    public function getTokenErrorDisplay(Token? t) returns string {
        if t is () {
            return "<no token>";
        }
        string s = t.getText();
        if s == "" {
            if t.getTokenType() == TokenEOF {
                s = "<EOF>";
            } else {
                s = "<" + t.getTokenType().toString() + ">";
            }
        }
        s = replaceAll(s, "\t", "\\t");
        s = replaceAll(s, "\n", "\\n");
        s = replaceAll(s, "\r", "\\r");

        return "'" + s + "'";
    }

    public function getErrorListenerDispatch() returns ErrorListener {
        return newProxyErrorListener(self.listeners);
    }

    // Sempred embedding structs need to override this if there are sempreds or actions
    // that the ATN interpreter needs to execute
    public function sempred(RuleContext? _p1, int _p2, int _p3) returns boolean {
        return true;
    }

    // Precpred embedding structs need to override this if there are preceding predicates
    // that the ATN interpreter needs to execute
    public function precpred(RuleContext? _p1, int _p2) returns boolean {
        return true;
    }
}

public function newBaseRecognizer() returns BaseRecognizer {
    BaseRecognizer rec = new;
    rec.listeners = [ConsoleErrorListenerINSTANCE];
    rec.state = -1;
    return rec;
}

//goland:noinspection GoUnusedGlobalVariable
map<int> tokenTypeMapCache = {};

//goland:noinspection GoUnusedGlobalVariable
map<int> ruleIndexMapCache = {};
