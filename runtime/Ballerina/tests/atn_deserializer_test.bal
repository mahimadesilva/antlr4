import ballerina/test;

// The ATNs of experiments/ref/atn/DLexer.g4 and DParser.g4 (local only), serialized by the
// tool's Java target, and Java's ATNDeserializer's view of them, printed by
// experiments/ref/AtnDeserializerCheck.java (D158). dumpATN prints the same view.

function stateNumberOf(ATNState? s) returns int => s is () ? -1 : s.getStateNumber();

function dumpATN(ATN atn) returns string[] {
    string[] out = ["type " + atn.grammarType.toString() + " max " + atn.maxTokenType.toString()];
    foreach ATNState? st in atn.states {
        if st is () {
            out.push("null");
            continue;
        }
        string[] b = ["s", st.getStateNumber().toString(), " t", st.getStateType().toString(), " r", st.getRuleIndex().toString(),
            " e", st.getEpsilonOnlyTransitions() ? "1" : "0"];
        if st is DecisionState {
            b.push(" d", st.getDecision().toString(), " ng", st.getNonGreedy() ? "1" : "0");
        }
        if st is BlockStartState {
            b.push(" end", stateNumberOf(st.getEndState()).toString());
        }
        if st is BlockEndState {
            b.push(" start", stateNumberOf(st.startState).toString());
        }
        if st is PlusBlockStartState {
            b.push(" lb", stateNumberOf(st.loopBackState).toString());
        }
        if st is StarLoopEntryState {
            b.push(" lb", stateNumberOf(st.loopBackState).toString(), " prd", st.precedenceRuleDecision ? "1" : "0");
        }
        if st is LoopEndState {
            b.push(" lb", stateNumberOf(st.loopBackState).toString());
        }
        if st is RuleStartState {
            b.push(" stop", stateNumberOf(st.stopState).toString(), " prec", st.isPrecedenceRule ? "1" : "0");
        }
        foreach Transition t in st.getTransitions() {
            b.push(" -> ", t.getSerializationType().toString(), ":", stateNumberOf(t.getTarget()).toString());
            if t is RuleTransition {
                b.push(" rule ", t.ruleIndex.toString(), " ", t.precedence.toString(), " ", stateNumberOf(t.followState).toString());
            }
            if t is EpsilonTransition {
                b.push(" opr ", t.outermostPrecedenceReturn.toString());
            }
            if t is PredicateTransition {
                b.push(" pred ", t.ruleIndex.toString(), " ", t.predIndex.toString(), " ", t.isCtxDependent ? "1" : "0");
            }
            if t is PrecedencePredicateTransition {
                b.push(" prec ", t.precedence.toString());
            }
            if t is ActionTransition {
                b.push(" act ", t.ruleIndex.toString(), " ", t.actionIndex.toString(), " ", t.isCtxDependent ? "1" : "0");
            }
            IntervalSet? label = t.getLabel();
            if label !is () {
                foreach Interval i in label.intervals {
                    // Go's intervals are half-open (K19)
                    b.push(" ", i.'start.toString(), "..", (i.stop - 1).toString());
                }
            }
        }
        out.push(string:'join("", ...b));
    }
    string[] d = ["decisions"];
    foreach DecisionState s in atn.decisionToState {
        d.push(" ", s.getStateNumber().toString());
    }
    out.push(string:'join("", ...d));
    string[] r = ["rules"];
    foreach int i in 0 ..< atn.ruleToStartState.length() {
        r.push(" ", stateNumberOf(atn.ruleToStartState[i]).toString(), "/", stateNumberOf(atn.ruleToStopState[i]).toString());
        if atn.grammarType == ATNTypeLexer {
            r.push("/", atn.ruleToTokenType[i].toString());
        }
    }
    out.push(string:'join("", ...r));
    string[] m = ["modes"];
    foreach ATNState? s in atn.modeToStartState {
        m.push(" ", stateNumberOf(s).toString());
    }
    out.push(string:'join("", ...m));
    if atn.grammarType == ATNTypeLexer {
        string[] a = ["actions"];
        foreach LexerAction? x in atn.lexerActions {
            LexerAction y = <LexerAction>x;
            a.push(" ", y.getActionType().toString(), "/", y.hash().toString());
        }
        out.push(string:'join("", ...a));
    }
    return out;
}

@test:Config {}
function atnDeserializerMatchesJavaOnLexer() {
    test:assertEquals(dumpATN(newATNDeserializer(()).deserialize(dLexerATN)), dLexerDump);
    // the bypass option applies to parser ATNs only
    ATNDeserializationOptions o = newATNDeserializationOptions(());
    o.setGenerateRuleBypassTransitions(true);
    test:assertEquals(dumpATN(newATNDeserializer(o).deserialize(dLexerATN)), dLexerDump);
}

@test:Config {}
function atnDeserializerMatchesJavaOnParser() {
    test:assertEquals(dumpATN(newATNDeserializer(()).deserialize(dParserATN)), dParserDump);
}

@test:Config {}
function atnDeserializerPanicsLikeGo() {
    ATN|error r = trap newATNDeserializer(()).deserialize([3]);
    test:assertEquals((<error>r).message(), "Could not deserialize ATN with version 3 (expected 4).");
    // K99: Go's messages
    r = trap newATNDeserializer(()).deserialize([4, 0, 1, 1, 99, 0]);
    test:assertEquals((<error>r).message(), "state type 99 is invalid");
    // K101: Go's write to a parser ATN's nil ruleToTokenType panics (Java builds the bypass
    // states; experiments/ref/AtnDeserializerCheck.java prints their number)
    ATNDeserializationOptions o = newATNDeserializationOptions(());
    o.setGenerateRuleBypassTransitions(true);
    r = trap newATNDeserializer(o).deserialize(dParserATN);
    test:assertEquals((<error>r).message(), "index out of range [0] with length 0");

    test:assertEquals(stringInSlice("b", ["a", "b"]), 1);
    test:assertEquals(stringInSlice("c", ["a", "b"]), -1);
}

final int[] dLexerATN = [4, 0, 11, 100, 6, -1, 6, -1, 2, 0, 7, 0, 2, 1, 7, 1, 2, 2, 7, 2, 2, 3, 7, 3, 2, 4, 7, 4, 2, 5, 7, 5, 2, 6, 7, 6, 2, 7, 7, 7, 2, 8, 7, 8, 2, 9, 7, 9, 2, 10, 7, 10, 2, 11, 7, 11, 1, 0, 1, 0, 5, 0, 29, 8, 0, 10, 0, 12, 0, 32, 9, 0, 1, 1, 1, 1, 1, 1, 5, 1, 37, 8, 1, 10, 1, 12, 1, 40, 9, 1, 3, 1, 42, 8, 1, 1, 2, 1, 2, 5, 2, 46, 8, 2, 10, 2, 12, 2, 49, 9, 2, 1, 2, 1, 2, 1, 3, 4, 3, 54, 8, 3, 11, 3, 12, 3, 55, 1, 3, 1, 3, 1, 4, 1, 4, 1, 4, 1, 4, 5, 4, 64, 8, 4, 10, 4, 12, 4, 67, 9, 4, 1, 4, 1, 4, 1, 4, 1, 4, 1, 5, 1, 5, 1, 5, 1, 5, 1, 6, 1, 6, 1, 6, 1, 6, 1, 6, 1, 6, 1, 7, 1, 7, 1, 8, 1, 8, 1, 8, 1, 9, 1, 9, 1, 9, 1, 9, 1, 10, 1, 10, 1, 10, 1, 10, 1, 11, 4, 11, 97, 8, 11, 11, 11, 12, 11, 98, 1, 65, 0, 12, 2, 1, 4, 2, 6, 3, 8, 4, 10, 5, 12, 6, 14, 0, 16, 7, 18, 8, 20, 11, 22, 9, 24, 10, 2, 0, 1, 7, 3, 0, 65, 90, 95, 95, 97, 122, 4, 0, 48, 57, 65, 90, 95, 95, 97, 122, 1, 0, 49, 57, 1, 0, 48, 57, 3, 0, 10, 10, 13, 13, 34, 34, 3, 0, 9, 10, 13, 13, 32, 32, 1, 0, 62, 62, 105, 0, 2, 1, 0, 0, 0, 0, 4, 1, 0, 0, 0, 0, 6, 1, 0, 0, 0, 0, 8, 1, 0, 0, 0, 0, 10, 1, 0, 0, 0, 0, 12, 1, 0, 0, 0, 0, 14, 1, 0, 0, 0, 0, 16, 1, 0, 0, 0, 0, 18, 1, 0, 0, 0, 0, 20, 1, 0, 0, 0, 1, 22, 1, 0, 0, 0, 1, 24, 1, 0, 0, 0, 2, 26, 1, 0, 0, 0, 4, 41, 1, 0, 0, 0, 6, 43, 1, 0, 0, 0, 8, 53, 1, 0, 0, 0, 10, 59, 1, 0, 0, 0, 12, 72, 1, 0, 0, 0, 14, 76, 1, 0, 0, 0, 16, 82, 1, 0, 0, 0, 18, 84, 1, 0, 0, 0, 20, 87, 1, 0, 0, 0, 22, 91, 1, 0, 0, 0, 24, 96, 1, 0, 0, 0, 26, 30, 7, 0, 0, 0, 27, 29, 7, 1, 0, 0, 28, 27, 1, 0, 0, 0, 29, 32, 1, 0, 0, 0, 30, 28, 1, 0, 0, 0, 30, 31, 1, 0, 0, 0, 31, 3, 1, 0, 0, 0, 32, 30, 1, 0, 0, 0, 33, 42, 5, 48, 0, 0, 34, 38, 7, 2, 0, 0, 35, 37, 7, 3, 0, 0, 36, 35, 1, 0, 0, 0, 37, 40, 1, 0, 0, 0, 38, 36, 1, 0, 0, 0, 38, 39, 1, 0, 0, 0, 39, 42, 1, 0, 0, 0, 40, 38, 1, 0, 0, 0, 41, 33, 1, 0, 0, 0, 41, 34, 1, 0, 0, 0, 42, 5, 1, 0, 0, 0, 43, 47, 5, 34, 0, 0, 44, 46, 8, 4, 0, 0, 45, 44, 1, 0, 0, 0, 46, 49, 1, 0, 0, 0, 47, 45, 1, 0, 0, 0, 47, 48, 1, 0, 0, 0, 48, 50, 1, 0, 0, 0, 49, 47, 1, 0, 0, 0, 50, 51, 5, 34, 0, 0, 51, 7, 1, 0, 0, 0, 52, 54, 7, 5, 0, 0, 53, 52, 1, 0, 0, 0, 54, 55, 1, 0, 0, 0, 55, 53, 1, 0, 0, 0, 55, 56, 1, 0, 0, 0, 56, 57, 1, 0, 0, 0, 57, 58, 6, 3, 0, 0, 58, 9, 1, 0, 0, 0, 59, 60, 5, 47, 0, 0, 60, 61, 5, 47, 0, 0, 61, 65, 1, 0, 0, 0, 62, 64, 9, 0, 0, 0, 63, 62, 1, 0, 0, 0, 64, 67, 1, 0, 0, 0, 65, 66, 1, 0, 0, 0, 65, 63, 1, 0, 0, 0, 66, 68, 1, 0, 0, 0, 67, 65, 1, 0, 0, 0, 68, 69, 5, 10, 0, 0, 69, 70, 1, 0, 0, 0, 70, 71, 6, 4, 1, 0, 71, 11, 1, 0, 0, 0, 72, 73, 5, 60, 0, 0, 73, 74, 1, 0, 0, 0, 74, 75, 6, 5, 2, 0, 75, 13, 1, 0, 0, 0, 76, 77, 4, 6, 0, 0, 77, 78, 5, 107, 0, 0, 78, 79, 5, 119, 0, 0, 79, 80, 1, 0, 0, 0, 80, 81, 6, 6, 3, 0, 81, 15, 1, 0, 0, 0, 82, 83, 5, 128512, 0, 0, 83, 17, 1, 0, 0, 0, 84, 85, 5, 64, 0, 0, 85, 86, 6, 8, 4, 0, 86, 19, 1, 0, 0, 0, 87, 88, 5, 35, 0, 0, 88, 89, 1, 0, 0, 0, 89, 90, 6, 9, 5, 0, 90, 21, 1, 0, 0, 0, 91, 92, 5, 62, 0, 0, 92, 93, 1, 0, 0, 0, 93, 94, 6, 10, 6, 0, 94, 23, 1, 0, 0, 0, 95, 97, 8, 6, 0, 0, 96, 95, 1, 0, 0, 0, 97, 98, 1, 0, 0, 0, 98, 96, 1, 0, 0, 0, 98, 99, 1, 0, 0, 0, 99, 25, 1, 0, 0, 0, 9, 0, 1, 30, 38, 41, 47, 55, 65, 98, 7, 6, 0, 0, 0, 2, 0, 5, 1, 0, 7, 1, 0, 1, 8, 0, 3, 0, 0, 4, 0, 0];
final string[] dLexerDump = [
    "type 0 max 11",
    "s0 t6 r-1 e1 d0 ng0 -> 1:2 opr -1 -> 1:4 opr -1 -> 1:6 opr -1 -> 1:8 opr -1 -> 1:10 opr -1 -> 1:12 opr -1 -> 1:14 opr -1 -> 1:16 opr -1 -> 1:18 opr -1 -> 1:20 opr -1",
    "s1 t6 r-1 e1 d1 ng0 -> 1:22 opr -1 -> 1:24 opr -1",
    "s2 t2 r0 e1 stop3 prec0 -> 1:26 opr -1",
    "s3 t7 r0 e0",
    "s4 t2 r1 e1 stop5 prec0 -> 1:41 opr -1",
    "s5 t7 r1 e0",
    "s6 t2 r2 e1 stop7 prec0 -> 1:43 opr -1",
    "s7 t7 r2 e0",
    "s8 t2 r3 e1 stop9 prec0 -> 1:53 opr -1",
    "s9 t7 r3 e0",
    "s10 t2 r4 e1 stop11 prec0 -> 1:59 opr -1",
    "s11 t7 r4 e0",
    "s12 t2 r5 e1 stop13 prec0 -> 1:72 opr -1",
    "s13 t7 r5 e0",
    "s14 t2 r6 e1 stop15 prec0 -> 1:76 opr -1",
    "s15 t7 r6 e0",
    "s16 t2 r7 e1 stop17 prec0 -> 1:82 opr -1",
    "s17 t7 r7 e0",
    "s18 t2 r8 e1 stop19 prec0 -> 1:84 opr -1",
    "s19 t7 r8 e0",
    "s20 t2 r9 e1 stop21 prec0 -> 1:87 opr -1",
    "s21 t7 r9 e0",
    "s22 t2 r10 e1 stop23 prec0 -> 1:91 opr -1",
    "s23 t7 r10 e0",
    "s24 t2 r11 e1 stop25 prec0 -> 1:96 opr -1",
    "s25 t7 r11 e0",
    "s26 t1 r0 e0 -> 7:30 65..90 95..95 97..122",
    "s27 t1 r0 e0 -> 7:29 48..57 65..90 95..95 97..122",
    "s28 t5 r0 e1 d-1 ng0 end29 -> 1:27 opr -1",
    "s29 t8 r0 e1 start28 -> 1:32 opr -1",
    "s30 t10 r0 e1 d2 ng0 lb32 prd0 -> 1:28 opr -1 -> 1:31 opr -1",
    "s31 t12 r0 e1 lb32 -> 1:3 opr -1",
    "s32 t9 r0 e1 -> 1:30 opr -1",
    "s33 t1 r1 e0 -> 5:42 48..48",
    "s34 t1 r1 e0 -> 7:38 49..57",
    "s35 t1 r1 e0 -> 7:37 48..57",
    "s36 t5 r1 e1 d-1 ng0 end37 -> 1:35 opr -1",
    "s37 t8 r1 e1 start36 -> 1:40 opr -1",
    "s38 t10 r1 e1 d3 ng0 lb40 prd0 -> 1:36 opr -1 -> 1:39 opr -1",
    "s39 t12 r1 e1 lb40 -> 1:42 opr -1",
    "s40 t9 r1 e1 -> 1:38 opr -1",
    "s41 t3 r1 e1 d4 ng0 end42 -> 1:33 opr -1 -> 1:34 opr -1",
    "s42 t8 r1 e1 start41 -> 1:5 opr -1",
    "s43 t1 r2 e0 -> 5:47 34..34",
    "s44 t1 r2 e0 -> 8:46 10..10 13..13 34..34",
    "s45 t5 r2 e1 d-1 ng0 end46 -> 1:44 opr -1",
    "s46 t8 r2 e1 start45 -> 1:49 opr -1",
    "s47 t10 r2 e1 d5 ng0 lb49 prd0 -> 1:45 opr -1 -> 1:48 opr -1",
    "s48 t12 r2 e1 lb49 -> 1:50 opr -1",
    "s49 t9 r2 e1 -> 1:47 opr -1",
    "s50 t1 r2 e0 -> 5:51 34..34",
    "s51 t1 r2 e1 -> 1:7 opr -1",
    "s52 t1 r3 e0 -> 7:54 9..10 13..13 32..32",
    "s53 t4 r3 e1 d-1 ng0 end54 lb55 -> 1:52 opr -1",
    "s54 t8 r3 e1 start53 -> 1:55 opr -1",
    "s55 t11 r3 e1 d6 ng0 -> 1:53 opr -1 -> 1:56 opr -1",
    "s56 t12 r3 e1 lb55 -> 1:57 opr -1",
    "s57 t1 r3 e1 -> 6:58 act 3 0 0",
    "s58 t1 r3 e1 -> 1:9 opr -1",
    "s59 t1 r4 e0 -> 5:60 47..47",
    "s60 t1 r4 e0 -> 5:61 47..47",
    "s61 t1 r4 e1 -> 1:65 opr -1",
    "s62 t1 r4 e0 -> 9:64",
    "s63 t5 r4 e1 d-1 ng0 end64 -> 1:62 opr -1",
    "s64 t8 r4 e1 start63 -> 1:67 opr -1",
    "s65 t10 r4 e1 d7 ng1 lb67 prd0 -> 1:66 opr -1 -> 1:63 opr -1",
    "s66 t12 r4 e1 lb67 -> 1:68 opr -1",
    "s67 t9 r4 e1 -> 1:65 opr -1",
    "s68 t1 r4 e0 -> 5:69 10..10",
    "s69 t1 r4 e1 -> 1:70 opr -1",
    "s70 t1 r4 e1 -> 6:71 act 4 1 0",
    "s71 t1 r4 e1 -> 1:11 opr -1",
    "s72 t1 r5 e0 -> 5:73 60..60",
    "s73 t1 r5 e1 -> 1:74 opr -1",
    "s74 t1 r5 e1 -> 6:75 act 5 2 0",
    "s75 t1 r5 e1 -> 1:13 opr -1",
    "s76 t1 r6 e1 -> 4:77 pred 6 0 0",
    "s77 t1 r6 e0 -> 5:78 107..107",
    "s78 t1 r6 e0 -> 5:79 119..119",
    "s79 t1 r6 e1 -> 1:80 opr -1",
    "s80 t1 r6 e1 -> 6:81 act 6 3 0",
    "s81 t1 r6 e1 -> 1:15 opr -1",
    "s82 t1 r7 e0 -> 5:83 128512..128512",
    "s83 t1 r7 e1 -> 1:17 opr -1",
    "s84 t1 r8 e0 -> 5:85 64..64",
    "s85 t1 r8 e1 -> 6:86 act 8 4 0",
    "s86 t1 r8 e1 -> 1:19 opr -1",
    "s87 t1 r9 e0 -> 5:88 35..35",
    "s88 t1 r9 e1 -> 1:89 opr -1",
    "s89 t1 r9 e1 -> 6:90 act 9 5 0",
    "s90 t1 r9 e1 -> 1:21 opr -1",
    "s91 t1 r10 e0 -> 5:92 62..62",
    "s92 t1 r10 e1 -> 1:93 opr -1",
    "s93 t1 r10 e1 -> 6:94 act 10 6 0",
    "s94 t1 r10 e1 -> 1:23 opr -1",
    "s95 t1 r11 e0 -> 8:97 62..62",
    "s96 t4 r11 e1 d-1 ng0 end97 lb98 -> 1:95 opr -1",
    "s97 t8 r11 e1 start96 -> 1:98 opr -1",
    "s98 t11 r11 e1 d8 ng0 -> 1:96 opr -1 -> 1:99 opr -1",
    "s99 t12 r11 e1 lb98 -> 1:25 opr -1",
    "decisions 0 1 30 38 41 47 55 65 98",
    "rules 2/3/1 4/5/2 6/7/3 8/9/4 10/11/5 12/13/6 14/15/0 16/17/7 18/19/8 20/21/11 22/23/9 24/25/10",
    "modes 0 1",
    "actions 6/-975490194 0/-521439366 5/-519309861 7/-368698826 1/1616325583 3/847579505 4/1889779975"
];
final int[] dParserATN = [4, 1, 17, 81, 2, 0, 7, 0, 2, 1, 7, 1, 2, 2, 7, 2, 2, 3, 7, 3, 2, 4, 7, 4, 1, 0, 4, 0, 12, 8, 0, 11, 0, 12, 0, 13, 1, 0, 1, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 3, 1, 33, 8, 1, 1, 1, 3, 1, 36, 8, 1, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 3, 2, 51, 8, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 5, 2, 62, 8, 2, 10, 2, 12, 2, 65, 9, 2, 1, 3, 1, 3, 1, 3, 5, 3, 70, 8, 3, 10, 3, 12, 3, 73, 9, 3, 1, 3, 3, 3, 76, 8, 3, 1, 4, 1, 4, 1, 4, 1, 4, 0, 1, 4, 5, 0, 2, 4, 6, 8, 0, 3, 1, 0, 6, 7, 1, 0, 8, 9, 2, 0, 1, 1, 15, 16, 89, 0, 11, 1, 0, 0, 0, 2, 35, 1, 0, 0, 0, 4, 50, 1, 0, 0, 0, 6, 75, 1, 0, 0, 0, 8, 77, 1, 0, 0, 0, 10, 12, 3, 2, 1, 0, 11, 10, 1, 0, 0, 0, 12, 13, 1, 0, 0, 0, 13, 11, 1, 0, 0, 0, 13, 14, 1, 0, 0, 0, 14, 15, 1, 0, 0, 0, 15, 16, 5, 0, 0, 1, 16, 1, 1, 0, 0, 0, 17, 18, 3, 4, 2, 0, 18, 19, 5, 1, 0, 0, 19, 36, 1, 0, 0, 0, 20, 21, 5, 15, 0, 0, 21, 22, 5, 2, 0, 0, 22, 23, 3, 4, 2, 0, 23, 24, 5, 1, 0, 0, 24, 25, 6, 1, -1, 0, 25, 36, 1, 0, 0, 0, 26, 27, 5, 3, 0, 0, 27, 28, 3, 4, 2, 0, 28, 29, 5, 4, 0, 0, 29, 32, 3, 2, 1, 0, 30, 31, 5, 5, 0, 0, 31, 33, 3, 2, 1, 0, 32, 30, 1, 0, 0, 0, 32, 33, 1, 0, 0, 0, 33, 36, 1, 0, 0, 0, 34, 36, 5, 1, 0, 0, 35, 17, 1, 0, 0, 0, 35, 20, 1, 0, 0, 0, 35, 26, 1, 0, 0, 0, 35, 34, 1, 0, 0, 0, 36, 3, 1, 0, 0, 0, 37, 38, 6, 2, -1, 0, 38, 39, 5, 11, 0, 0, 39, 40, 3, 4, 2, 0, 40, 41, 5, 12, 0, 0, 41, 51, 1, 0, 0, 0, 42, 51, 5, 15, 0, 0, 43, 51, 5, 16, 0, 0, 44, 45, 4, 2, 0, 0, 45, 46, 5, 9, 0, 0, 46, 51, 3, 4, 2, 2, 47, 48, 4, 2, 1, 0, 48, 49, 5, 13, 0, 0, 49, 51, 3, 4, 2, 1, 50, 37, 1, 0, 0, 0, 50, 42, 1, 0, 0, 0, 50, 43, 1, 0, 0, 0, 50, 44, 1, 0, 0, 0, 50, 47, 1, 0, 0, 0, 51, 63, 1, 0, 0, 0, 52, 53, 10, 8, 0, 0, 53, 54, 7, 0, 0, 0, 54, 62, 3, 4, 2, 9, 55, 56, 10, 7, 0, 0, 56, 57, 7, 1, 0, 0, 57, 62, 3, 4, 2, 8, 58, 59, 10, 6, 0, 0, 59, 60, 5, 10, 0, 0, 60, 62, 3, 4, 2, 6, 61, 52, 1, 0, 0, 0, 61, 55, 1, 0, 0, 0, 61, 58, 1, 0, 0, 0, 62, 65, 1, 0, 0, 0, 63, 61, 1, 0, 0, 0, 63, 64, 1, 0, 0, 0, 64, 5, 1, 0, 0, 0, 65, 63, 1, 0, 0, 0, 66, 71, 5, 15, 0, 0, 67, 68, 5, 14, 0, 0, 68, 70, 5, 15, 0, 0, 69, 67, 1, 0, 0, 0, 70, 73, 1, 0, 0, 0, 71, 69, 1, 0, 0, 0, 71, 72, 1, 0, 0, 0, 72, 76, 1, 0, 0, 0, 73, 71, 1, 0, 0, 0, 74, 76, 1, 0, 0, 0, 75, 66, 1, 0, 0, 0, 75, 74, 1, 0, 0, 0, 76, 7, 1, 0, 0, 0, 77, 78, 8, 2, 0, 0, 78, 79, 9, 0, 0, 0, 79, 9, 1, 0, 0, 0, 8, 13, 32, 35, 50, 61, 63, 71, 75];
final string[] dParserDump = [
    "type 1 max 17",
    "s0 t2 r0 e1 stop1 prec0 -> 1:11 opr -1",
    "s1 t7 r0 e0",
    "s2 t2 r1 e1 stop3 prec0 -> 1:35 opr -1",
    "s3 t7 r1 e1 -> 1:12 opr -1 -> 1:32 opr -1 -> 1:33 opr -1",
    "s4 t2 r2 e1 stop5 prec1 -> 1:50 opr -1",
    "s5 t7 r2 e1 -> 1:18 opr 2 -> 1:23 opr 2 -> 1:28 opr 2 -> 1:40 opr 2 -> 1:51 opr -1 -> 1:62 opr -1",
    "s6 t2 r3 e1 stop7 prec0 -> 1:75 opr -1",
    "s7 t7 r3 e0",
    "s8 t2 r4 e1 stop9 prec0 -> 1:77 opr -1",
    "s9 t7 r4 e0",
    "s10 t1 r0 e1 -> 3:2 rule 1 0 12",
    "s11 t4 r0 e1 d-1 ng0 end12 lb13 -> 1:10 opr -1",
    "s12 t8 r0 e1 start11 -> 1:13 opr -1",
    "s13 t11 r0 e1 d0 ng0 -> 1:11 opr -1 -> 1:14 opr -1",
    "s14 t12 r0 e1 lb13 -> 1:15 opr -1",
    "s15 t1 r0 e0 -> 5:16 -1..-1",
    "s16 t1 r0 e1 -> 1:1 opr -1",
    "s17 t1 r1 e1 -> 3:4 rule 2 0 18",
    "s18 t1 r1 e0 -> 5:19 1..1",
    "s19 t1 r1 e1 -> 1:36 opr -1",
    "s20 t1 r1 e0 -> 5:21 15..15",
    "s21 t1 r1 e0 -> 5:22 2..2",
    "s22 t1 r1 e1 -> 3:4 rule 2 0 23",
    "s23 t1 r1 e0 -> 5:24 1..1",
    "s24 t1 r1 e1 -> 6:25 act 1 -1 0",
    "s25 t1 r1 e1 -> 1:36 opr -1",
    "s26 t1 r1 e0 -> 5:27 3..3",
    "s27 t1 r1 e1 -> 3:4 rule 2 0 28",
    "s28 t1 r1 e0 -> 5:29 4..4",
    "s29 t1 r1 e1 -> 3:2 rule 1 0 32",
    "s30 t1 r1 e0 -> 5:31 5..5",
    "s31 t1 r1 e1 -> 3:2 rule 1 0 33",
    "s32 t3 r1 e1 d1 ng0 end33 -> 1:30 opr -1 -> 1:33 opr -1",
    "s33 t8 r1 e1 start32 -> 1:36 opr -1",
    "s34 t1 r1 e0 -> 5:36 1..1",
    "s35 t3 r1 e1 d2 ng0 end36 -> 1:17 opr -1 -> 1:20 opr -1 -> 1:26 opr -1 -> 1:34 opr -1",
    "s36 t8 r1 e1 start35 -> 1:3 opr -1",
    "s37 t1 r2 e1 -> 6:38 act 2 -1 0",
    "s38 t1 r2 e0 -> 5:39 11..11",
    "s39 t1 r2 e1 -> 3:4 rule 2 0 40",
    "s40 t1 r2 e0 -> 5:41 12..12",
    "s41 t1 r2 e1 -> 1:51 opr -1",
    "s42 t1 r2 e0 -> 5:51 15..15",
    "s43 t1 r2 e0 -> 5:51 16..16",
    "s44 t1 r2 e1 -> 4:45 pred 2 0 0",
    "s45 t1 r2 e0 -> 5:46 9..9",
    "s46 t1 r2 e1 -> 3:4 rule 2 2 51",
    "s47 t1 r2 e1 -> 4:48 pred 2 1 0",
    "s48 t1 r2 e0 -> 5:49 13..13",
    "s49 t1 r2 e1 -> 3:4 rule 2 1 51",
    "s50 t3 r2 e1 d3 ng0 end51 -> 1:37 opr -1 -> 1:42 opr -1 -> 1:43 opr -1 -> 1:44 opr -1 -> 1:47 opr -1",
    "s51 t8 r2 e1 start50 -> 1:63 opr -1",
    "s52 t1 r2 e1 -> 10:53 prec 8",
    "s53 t1 r2 e0 -> 7:54 6..7",
    "s54 t1 r2 e1 -> 3:4 rule 2 9 62",
    "s55 t1 r2 e1 -> 10:56 prec 7",
    "s56 t1 r2 e0 -> 7:57 8..9",
    "s57 t1 r2 e1 -> 3:4 rule 2 8 62",
    "s58 t1 r2 e1 -> 10:59 prec 6",
    "s59 t1 r2 e0 -> 5:60 10..10",
    "s60 t1 r2 e1 -> 3:4 rule 2 6 62",
    "s61 t5 r2 e1 d4 ng0 end62 -> 1:52 opr -1 -> 1:55 opr -1 -> 1:58 opr -1",
    "s62 t8 r2 e1 start61 -> 1:65 opr -1",
    "s63 t10 r2 e1 d5 ng0 lb65 prd1 -> 1:61 opr -1 -> 1:64 opr -1",
    "s64 t12 r2 e1 lb65 -> 1:5 opr -1",
    "s65 t9 r2 e1 -> 1:63 opr -1",
    "s66 t1 r3 e0 -> 5:71 15..15",
    "s67 t1 r3 e0 -> 5:68 14..14",
    "s68 t1 r3 e0 -> 5:70 15..15",
    "s69 t5 r3 e1 d-1 ng0 end70 -> 1:67 opr -1",
    "s70 t8 r3 e1 start69 -> 1:73 opr -1",
    "s71 t10 r3 e1 d6 ng0 lb73 prd0 -> 1:69 opr -1 -> 1:72 opr -1",
    "s72 t12 r3 e1 lb73 -> 1:76 opr -1",
    "s73 t9 r3 e1 -> 1:71 opr -1",
    "s74 t1 r3 e1 -> 1:76 opr -1",
    "s75 t3 r3 e1 d7 ng0 end76 -> 1:66 opr -1 -> 1:74 opr -1",
    "s76 t8 r3 e1 start75 -> 1:7 opr -1",
    "s77 t1 r4 e0 -> 8:78 1..1 15..16",
    "s78 t1 r4 e0 -> 9:79",
    "s79 t1 r4 e1 -> 1:9 opr -1",
    "s80 t1 r4 e0",
    "decisions 13 32 35 50 61 63 71 75",
    "rules 0/1 2/3 4/5 6/7 8/9",
    "modes"
];
// bypass (Java only; Go panics, K101): states 96
