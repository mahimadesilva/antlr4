// Copyright (c) 2012-2022 The ANTLR Project. All rights reserved.
// Use of this file is governed by the BSD 3-clause license that
// can be found in the LICENSE.txt file in the project root.

// DFASerializer is a DFA walker that knows how to dump the DFA states to serialized
// strings.
public class DFASerializer {
    DFA? dfa = ();
    // Never nil: NewDFASerializer replaces nil with an empty list.
    string[] literalNames = [];
    string[] symbolicNames = [];

    public function toString() returns string {
        DFA dfa = <DFA>self.dfa;
        if dfa.getS0() is () {
            return "";
        }

        string[] buf = [];
        DFAState[] states = dfa.sortedStates();

        foreach DFAState s in states {
            DFAState?[]? edges = s.edges;
            if edges !is () {
                int n = edges.length();

                foreach int j in 0 ..< n {
                    DFAState? t = edges[j];

                    if t !is () && t.stateNumber != 0x7FFFFFFF {
                        buf.push(self.getStateString(s));
                        buf.push("-");
                        buf.push(self.getEdgeLabel(j));
                        buf.push("->");
                        buf.push(self.getStateString(t));
                        buf.push("\n");
                    }
                }
            }
        }

        if buf.length() == 0 {
            return "";
        }

        return string:'join("", ...buf);
    }

    function getEdgeLabel(int i) returns string {
        // K25: Java's Vocabulary.getDisplayName(i - 1) skips a missing literal or symbolic
        // name ("" here); Go returned whatever was at the index. Go's tests that the lists
        // are not nil are always true here (see the fields).
        if i == 0 {
            return "EOF";
        } else if i - 1 < self.literalNames.length() && self.literalNames[i - 1] != "" {
            return self.literalNames[i - 1];
        } else if i - 1 < self.symbolicNames.length() && self.symbolicNames[i - 1] != "" {
            return self.symbolicNames[i - 1];
        }

        return (i - 1).toString();
    }

    public function getStateString(DFAState s) returns string {
        string a = "";
        string b = "";

        if s.isAcceptState {
            a = ":";
        }

        if s.requiresFullContext {
            b = "^";
        }

        string baseStateStr = a + "s" + s.stateNumber.toString() + b;

        if s.isAcceptState {
            PredPrediction[]? predicates = s.predicates;
            if predicates !is () {
                // K76: Java's Arrays.toString separates the predictions with ", ";
                // Go's fmt.Sprint separated them with a space.
                string[] ps = [];
                foreach PredPrediction p in predicates {
                    ps.push(p.toString());
                }
                return baseStateStr + "=>[" + string:'join(", ", ...ps) + "]";
            }

            return baseStateStr + "=>" + s.prediction.toString();
        }

        return baseStateStr;
    }
}

public function newDFASerializer(DFA? dfa, string[]? literalNames0, string[]? symbolicNames0) returns DFASerializer {
    // Go: if literalNames == nil { literalNames = make([]string, 0) } (E44)
    string[] literalNames = (literalNames0 is ()) ? [] : literalNames0;

    // Go: if symbolicNames == nil { symbolicNames = make([]string, 0) } (E44)
    string[] symbolicNames = (symbolicNames0 is ()) ? [] : symbolicNames0;

    DFASerializer d = new;
    d.dfa = dfa;
    d.literalNames = literalNames;
    d.symbolicNames = symbolicNames;
    return d;
}

public class LexerDFASerializer {
    DFASerializer base = new;

    function getEdgeLabel(int i) returns string {
        string[] sb = [];
        // sb.Grow(6) has no equivalent.
        sb.push("'");
        sb.push(stringFromRune(i));
        sb.push("'");
        return string:'join("", ...sb);
    }

    public function toString() returns string {
        DFA dfa = <DFA>self.base.dfa;
        if dfa.getS0() is () {
            return "";
        }

        string[] buf = [];
        DFAState[] states = dfa.sortedStates();

        foreach int i in 0 ..< states.length() {
            DFAState s = states[i];

            DFAState?[]? edges = s.edges;
            if edges !is () {
                int n = edges.length();

                foreach int j in 0 ..< n {
                    DFAState? t = edges[j];

                    if t !is () && t.stateNumber != 0x7FFFFFFF {
                        buf.push(self.getStateString(s));
                        buf.push("-");
                        buf.push(self.getEdgeLabel(j));
                        buf.push("->");
                        buf.push(self.getStateString(t));
                        buf.push("\n");
                    }
                }
            }
        }

        if buf.length() == 0 {
            return "";
        }

        return string:'join("", ...buf);
    }

    public function getStateString(DFAState s) returns string => self.base.getStateString(s);
}

public function newLexerDFASerializer(DFA? dfa) returns LexerDFASerializer {
    LexerDFASerializer l = new;
    l.base = newDFASerializer(dfa, (), ());
    return l;
}
