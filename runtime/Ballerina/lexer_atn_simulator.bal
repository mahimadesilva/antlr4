// Copyright (c) 2012-2022 The ANTLR Project. All rights reserved.
// Use of this file is governed by the BSD 3-clause license that
// can be found in the LICENSE.txt file in the project root.

import ballerina/io;

//goland:noinspection GoUnusedGlobalVariable
public int LexerATNSimulatorMinDFAEdge = 0;
public int LexerATNSimulatorMaxDFAEdge = 127; // forces unicode to stay in ATN

public int LexerATNSimulatorMatchCalls = 0;

// 'match returns the exception instead of panicking (Q3b).
public type ILexerATNSimulator object {
    *IATNSimulator;

    public function reset();
    public function 'match(CharStream input, int mode) returns int|RecognitionException;
    public function getCharPositionInLine() returns int;
    public function getLine() returns int;
    public function getText(CharStream input) returns string;
    public function consume(CharStream input);
};

public class LexerATNSimulator {
    *ILexerATNSimulator;

    BaseATNSimulator base = new;

    Lexer? recog = ();
    int predictionMode = 0;
    JPCMap2? mergeCache = ();
    int startIndex = 0;
    public int line = 0;
    public int charPositionInLine = 0;
    int mode = 0;
    SimState? prevAccept = ();
    public int matchCalls = 0;

    public function sharedContextCache() returns PredictionContextCache? => self.base.sharedContextCache();

    public function ATN() returns ATN? => self.base.ATN();

    public function decisionToDFA() returns DFA[] => self.base.decisionToDFA();

    function getCachedContext(PredictionContext? context) returns PredictionContext? => self.base.getCachedContext(context);

    function copyState(LexerATNSimulator simulator) {
        self.charPositionInLine = simulator.charPositionInLine;
        self.line = simulator.line;
        self.mode = simulator.mode;
        self.startIndex = simulator.startIndex;
    }

    // Q3b: returns the LexerNoViableAltException that Go panics with.
    public function 'match(CharStream input, int mode) returns int|RecognitionException {
        self.matchCalls += 1;
        self.mode = mode;
        int mark = input.mark();

        // Go: defer func() { input.Release(mark) }(); the release is written out before
        // each return.

        self.startIndex = input.index();
        (<SimState>self.prevAccept).reset();

        DFA dfa = self.base.decisionToDFA_[mode];

        DFAState? s0 = ();
        // Go: l.atn.stateMu.RLock() ... l.atn.stateMu.RUnlock()
        lock {
            s0 = dfa.getS0();
        }

        if s0 is () {
            int|RecognitionException predict = self.matchATN(input);
            input.release(mark);
            return predict;
        }

        int|RecognitionException predict2 = self.execATN(input, s0);
        input.release(mark);
        return predict2;
    }

    public function reset() {
        (<SimState>self.prevAccept).reset();
        self.startIndex = -1;
        self.line = 1;
        self.charPositionInLine = 0;
        self.mode = LexerDefaultMode;
    }

    public function matchATN(CharStream input) returns int|RecognitionException {
        ATNState? startState = (<ATN>self.base.atn).modeToStartState[self.mode];

        if runtimeConfig.lexerATNSimulatorDebug {
            io:println("MatchATN mode " + self.mode.toString() + " start: " + (<ATNState>startState).toString());
        }
        int oldMode = self.mode;
        ATNConfigSet s0Closure = self.computeStartState(input, <ATNState>startState);
        boolean suppressEdge = s0Closure.hasSemanticContext;
        s0Closure.hasSemanticContext = false;

        DFAState next = self.addDFAState(s0Closure, suppressEdge);

        int|RecognitionException predict = self.execATN(input, next);
        // Q3b: Go's panic skips the debug print
        if predict is RecognitionException {
            return predict;
        }

        if runtimeConfig.lexerATNSimulatorDebug {
            io:println("DFA after MatchATN: " + self.base.decisionToDFA_[oldMode].toLexerString());
        }
        return predict;
    }

    function execATN(CharStream input, DFAState ds0) returns int|RecognitionException {

        if runtimeConfig.lexerATNSimulatorDebug {
            io:println("start state closure=" + ds0.configs.toString());
        }
        if ds0.isAcceptState {
            // allow zero-Length tokens
            self.captureSimState(<SimState>self.prevAccept, input, ds0);
        }
        int t = input.LA(1);
        DFAState s = ds0; // s is current/from DFA state

        while true { // while more work
            if runtimeConfig.lexerATNSimulatorDebug {
                io:println("execATN loop starting closure: " + s.configs.toString());
            }

            // As we move src->trg, src->trg, we keep track of the previous trg to
            // avoid looking up the DFA state again, which is expensive.
            // If the previous target was already part of the DFA, we might
            // be able to avoid doing a reach operation upon t. If s!=nil,
            // it means that semantic predicates didn't prevent us from
            // creating a DFA state. Once we know s!=nil, we check to see if
            // the DFA state has an edge already for t. If so, we can just reuse
            // it's configuration set there's no point in re-computing it.
            // This is kind of like doing DFA simulation within the ATN
            // simulation because DFA simulation is really just a way to avoid
            // computing reach/closure sets. Technically, once we know that
            // we have a previously added DFA state, we could jump over to
            // the DFA simulator. But, that would mean popping back and forth
            // a lot and making things more complicated algorithmically.
            // This optimization makes a lot of sense for loops within DFA.
            // A character will take us back to an existing DFA state
            // that already has lots of edges out of it. e.g., .* in comments.
            DFAState? target0 = self.getExistingTargetState(s, t);
            // Go: if target == nil { target = l.computeTargetState(input, s, t) }
            DFAState target = target0 is () ? self.computeTargetState(input, s, t) : target0;
            // print("Computed:" + str(target))
            if target === ATNSimulatorError {
                break;
            }
            // If l is a consumable input element, make sure to consume before
            // capturing the accept state so the input index, line, and char
            // position accurately reflect the state of the interpreter at the
            // end of the token.
            if t != TokenEOF {
                self.consume(input);
            }
            if target.isAcceptState {
                self.captureSimState(<SimState>self.prevAccept, input, target);
                if t == TokenEOF {
                    break;
                }
            }
            t = input.LA(1);
            s = target; // flip current DFA target becomes new src/from state
        }

        return self.failOrAccept(<SimState>self.prevAccept, input, s.configs, t);
    }

    // Get an existing target state for an edge in the DFA. If the target state
    // for the edge has not yet been computed or is otherwise not available,
    // l method returns {@code nil}.
    //
    // @param s The current DFA state
    // @param t The next input symbol
    // @return The existing target DFA state for the given input symbol
    // {@code t}, or {@code nil} if the target state for l edge is not
    // already cached
    function getExistingTargetState(DFAState s, int t) returns DFAState? {
        if t < LexerATNSimulatorMinDFAEdge || t > LexerATNSimulatorMaxDFAEdge {
            return ();
        }

        // Go: l.atn.edgeMu.RLock(); defer l.atn.edgeMu.RUnlock()
        lock {
            if s.getEdges() is () {
                return ();
            }
            DFAState? target = s.getIthEdge(t - LexerATNSimulatorMinDFAEdge);
            if runtimeConfig.lexerATNSimulatorDebug && target !is () {
                io:println("reuse state " + s.stateNumber.toString() + " edge to " + target.stateNumber.toString());
            }
            return target;
        }
    }

    // computeTargetState computes a target state for an edge in the [DFA], and attempt to add the
    // computed state and corresponding edge to the [DFA].
    //
    // The func returns the computed target [DFA] state for the given input symbol t.
    // If this does not lead to a valid [DFA] state, this method
    // returns ATNSimulatorError.
    function computeTargetState(CharStream input, DFAState s, int t) returns DFAState {
        ATNConfigSet reach = newOrderedATNConfigSet();

        // if we don't find an existing DFA state
        // Fill reach starting from closure, following t transitions
        self.getReachableConfigSet(input, s.configs, reach, t);

        if reach.configs.length() == 0 { // we got nowhere on t from s
            if !reach.hasSemanticContext {
                // we got nowhere on t, don't panic out l knowledge it'd
                // cause a fail-over from DFA later.
                _ = self.addDFAEdge(s, t, ATNSimulatorError, ());
            }
            // stop when we can't Match any more char
            return ATNSimulatorError;
        }
        // Add an edge from s to target DFA found/created for reach
        return <DFAState>self.addDFAEdge(s, t, (), reach);
    }

    // Q3b: returns the LexerNoViableAltException that Go panics with.
    function failOrAccept(SimState prevAccept, CharStream input, ATNConfigSet reach, int t) returns int|RecognitionException {
        if (<SimState>self.prevAccept).dfaState !is () {
            LexerActionExecutor? lexerActionExecutor = (<DFAState>prevAccept.dfaState).lexerActionExecutor;
            self.accept(input, lexerActionExecutor, self.startIndex, prevAccept.index, prevAccept.line, prevAccept.column);
            return (<DFAState>prevAccept.dfaState).prediction;
        }

        // if no accept and EOF is first char, return EOF
        if t == TokenEOF && input.index() == self.startIndex {
            return TokenEOF;
        }

        return newLexerNoViableAltException(self.recog, input, self.startIndex, reach);
    }

    // getReachableConfigSet when given a starting configuration set, figures out all [ATN] configurations
    // we can reach upon input t.
    //
    // Parameter reach is a return parameter.
    function getReachableConfigSet(CharStream input, ATNConfigSet closure, ATNConfigSet reach, int t) {
        // l is used to Skip processing for configs which have a lower priority
        // than a runtimeConfig that already reached an accept state for the same rule
        int SkipAlt = ATNInvalidAltNumber;

        foreach ATNConfig cfg in closure.configs {
            boolean currentAltReachedAcceptState = cfg.getAlt() == SkipAlt;
            if currentAltReachedAcceptState && cfg.passedThroughNonGreedyDecision {
                continue;
            }

            if runtimeConfig.lexerATNSimulatorDebug {

                io:println("testing " + self.getTokenName(t) + " at " + cfg.toString());
            }

            foreach Transition trans in (<ATNState>cfg.getState()).getTransitions() {
                ATNState? target = self.getReachableTarget(trans, t);
                if target !is () {
                    LexerActionExecutor? lexerActionExecutor = cfg.lexerActionExecutor;
                    if lexerActionExecutor !is () {
                        lexerActionExecutor = lexerActionExecutor.fixOffsetBeforeMatch(input.index() - self.startIndex);
                    }
                    boolean treatEOFAsEpsilon = t == TokenEOF;
                    ATNConfig config = newLexerATNConfig3(cfg, target, lexerActionExecutor);
                    if self.closure(input, config, reach,
                            currentAltReachedAcceptState, true, treatEOFAsEpsilon) {
                        // any remaining configs for l alt have a lower priority
                        // than the one that just reached an accept state.
                        SkipAlt = cfg.getAlt();
                    }
                }
            }
        }
    }

    function accept(CharStream input, LexerActionExecutor? lexerActionExecutor, int startIndex, int index, int line, int charPos) {
        if runtimeConfig.lexerATNSimulatorDebug {
            io:println("ACTION " + sprint(lexerActionExecutor));
        }
        // seek to after last char in token
        input.seek(index);
        self.line = line;
        self.charPositionInLine = charPos;
        Lexer? recog = self.recog;
        if lexerActionExecutor !is () && recog !is () {
            lexerActionExecutor.execute(recog, input, startIndex);
        }
    }

    function getReachableTarget(Transition trans, int t) returns ATNState? {
        if trans.matches(t, 0, LexerMaxCharValue) {
            return trans.getTarget();
        }

        return ();
    }

    function computeStartState(CharStream input, ATNState p) returns ATNConfigSet {
        ATNConfigSet configs = newOrderedATNConfigSet();
        foreach int i in 0 ..< p.getTransitions().length() {
            ATNState? target = p.getTransitions()[i].getTarget();
            ATNConfig cfg = newLexerATNConfig6(target, i + 1, BasePredictionContextEMPTY);
            _ = self.closure(input, cfg, configs, false, false, false);
        }

        return configs;
    }

    // closure since the alternatives within any lexer decision are ordered by
    // preference, this method stops pursuing the closure as soon as an accept
    // state is reached. After the first accept state is reached by depth-first
    // search from runtimeConfig, all other (potentially reachable) states for
    // this rule would have a lower priority.
    //
    // The func returns true if an accept state is reached.
    function closure(CharStream input, ATNConfig config, ATNConfigSet configs,
            boolean currentAltReachedAcceptState0, boolean speculative, boolean treatEOFAsEpsilon) returns boolean {
        boolean currentAltReachedAcceptState = currentAltReachedAcceptState0;

        if runtimeConfig.lexerATNSimulatorDebug {
            io:println("closure(" + config.toString() + ")");
        }

        boolean ok = config.state is RuleStopState;
        if ok {

            if runtimeConfig.lexerATNSimulatorDebug {
                Lexer? recog = self.recog;
                if recog !is () {
                    io:println("closure at " + (<string[]>recog.getRuleNames())[(<ATNState>config.state).getRuleIndex()] + " rule stop " + config.toString());
                } else {
                    io:println("closure at rule stop " + config.toString());
                }
            }

            PredictionContext? context = config.context;
            if context is () || context.hasEmptyPath() {
                if context is () || context.isEmpty() {
                    _ = configs.add(config, ());
                    return true;
                }

                _ = configs.add(newLexerATNConfig2(config, config.state, BasePredictionContextEMPTY), ());
                currentAltReachedAcceptState = true;
            }
            // The return above has already narrowed context to non-nil, and Ballerina
            // rejects a test that can't fail, so Go's nil check reads the field.
            if config.context !is () && !context.isEmpty() {
                foreach int i in 0 ..< context.length() {
                    if context.getReturnState(i) != BasePredictionContextEmptyReturnState {
                        PredictionContext? newContext = context.getParent(i); // "pop" return state
                        ATNState? returnState = (<ATN>self.base.atn).states[context.getReturnState(i)];
                        ATNConfig cfg = newLexerATNConfig2(config, returnState, newContext);
                        currentAltReachedAcceptState = self.closure(input, cfg, configs, currentAltReachedAcceptState, speculative, treatEOFAsEpsilon);
                    }
                }
            }
            return currentAltReachedAcceptState;
        }
        // optimization
        if !(<ATNState>config.state).getEpsilonOnlyTransitions() {
            if !currentAltReachedAcceptState || !config.passedThroughNonGreedyDecision {
                _ = configs.add(config, ());
            }
        }
        foreach int j in 0 ..< (<ATNState>config.state).getTransitions().length() {
            Transition trans = (<ATNState>config.state).getTransitions()[j];
            ATNConfig? cfg = self.getEpsilonTarget(input, config, trans, configs, speculative, treatEOFAsEpsilon);
            if cfg !is () {
                currentAltReachedAcceptState = self.closure(input, cfg, configs,
                    currentAltReachedAcceptState, speculative, treatEOFAsEpsilon);
            }
        }
        return currentAltReachedAcceptState;
    }

    // side-effect: can alter configs.hasSemanticContext
    function getEpsilonTarget(CharStream input, ATNConfig config, Transition trans,
            ATNConfigSet configs, boolean speculative, boolean treatEOFAsEpsilon) returns ATNConfig? {

        ATNConfig? cfg = ();

        if trans.getSerializationType() == TransitionRULE {

            RuleTransition rt = <RuleTransition>trans;
            PredictionContext newContext = singletonBasePredictionContextCreate(config.context, (<ATNState>rt.followState).getStateNumber());
            cfg = newLexerATNConfig2(config, trans.getTarget(), newContext);

        } else if trans.getSerializationType() == TransitionPRECEDENCE {
            panic error("Precedence predicates are not supported in lexers.");
        } else if trans.getSerializationType() == TransitionPREDICATE {
            // Track traversing semantic predicates. If we traverse,
            // we cannot add a DFA state for l "reach" computation
            // because the DFA would not test the predicate again in the
            // future. Rather than creating collections of semantic predicates
            // like v3 and testing them on prediction, v4 will test them on the
            // fly all the time using the ATN not the DFA. This is slower but
            // semantically it's not used that often. One of the key elements to
            // l predicate mechanism is not adding DFA states that see
            // predicates immediately afterwards in the ATN. For example,

            // a : ID {p1}? | ID {p2}?

            // should create the start state for rule 'a' (to save start state
            // competition), but should not create target of ID state. The
            // collection of ATN states the following ID references includes
            // states reached by traversing predicates. Since l is when we
            // test them, we cannot cash the DFA state target of ID.

            PredicateTransition pt = <PredicateTransition>trans;

            if runtimeConfig.lexerATNSimulatorDebug {
                io:println("EVAL rule " + (<PredicateTransition>trans).ruleIndex.toString() + ":" + pt.predIndex.toString());
            }
            configs.hasSemanticContext = true;
            if self.evaluatePredicate(input, pt.ruleIndex, pt.predIndex, speculative) {
                cfg = newLexerATNConfig4(config, trans.getTarget());
            }
        } else if trans.getSerializationType() == TransitionACTION {
            PredictionContext? context = config.context;
            if context is () || context.hasEmptyPath() {
                // execute actions anywhere in the start rule for a token.
                //
                // TODO: if the entry rule is invoked recursively, some
                // actions may be executed during the recursive call. The
                // problem can appear when hasEmptyPath() is true but
                // isEmpty() is false. In this case, the config needs to be
                // split into two contexts - one with just the empty path
                // and another with everything but the empty path.
                // Unfortunately, the current algorithm does not allow
                // getEpsilonTarget to return two configurations, so
                // additional modifications are needed before we can support
                // the split operation.
                LexerActionExecutor lexerActionExecutor = lexerActionExecutorappend(config.lexerActionExecutor, <LexerAction>(<ATN>self.base.atn).lexerActions[(<ActionTransition>trans).actionIndex]);
                cfg = newLexerATNConfig3(config, trans.getTarget(), lexerActionExecutor);
            } else {
                // ignore actions in referenced rules
                cfg = newLexerATNConfig4(config, trans.getTarget());
            }
        } else if trans.getSerializationType() == TransitionEPSILON {
            cfg = newLexerATNConfig4(config, trans.getTarget());
        } else if trans.getSerializationType() == TransitionATOM ||
            trans.getSerializationType() == TransitionRANGE ||
            trans.getSerializationType() == TransitionSET {
            if treatEOFAsEpsilon {
                if trans.matches(TokenEOF, 0, LexerMaxCharValue) {
                    cfg = newLexerATNConfig4(config, trans.getTarget());
                }
            }
        }
        return cfg;
    }

    // evaluatePredicate eEvaluates a predicate specified in the lexer.
    //
    // If speculative is true, this method was called before
    // [consume] for the Matched character. This method should call
    // [consume] before evaluating the predicate to ensure position
    // sensitive values, including [GetText], [GetLine],
    // and [GetColumn], properly reflect the current
    // lexer state. This method should restore input and the simulator
    // to the original state before returning, i.e. undo the actions made by the
    // call to [Consume].
    //
    // The func returns true if the specified predicate evaluates to true.
    function evaluatePredicate(CharStream input, int ruleIndex, int predIndex, boolean speculative) returns boolean {
        Lexer? recog = self.recog;
        // assume true if no recognizer was provided
        if recog is () {
            return true;
        }
        if !speculative {
            return recog.sempred((), ruleIndex, predIndex);
        }
        int savedcolumn = self.charPositionInLine;
        int savedLine = self.line;
        int index = input.index();
        int marker = input.mark();

        // Go defers the restore below; it runs after Sempred returns.
        // defer func() {
        //     l.CharPositionInLine = savedcolumn
        //     l.Line = savedLine
        //     input.Seek(index)
        //     input.Release(marker)
        // }()

        self.consume(input);
        boolean result = recog.sempred((), ruleIndex, predIndex);

        self.charPositionInLine = savedcolumn;
        self.line = savedLine;
        input.seek(index);
        input.release(marker);

        return result;
    }

    function captureSimState(SimState settings, CharStream input, DFAState dfaState) {
        settings.index = input.index();
        settings.line = self.line;
        settings.column = self.charPositionInLine;
        settings.dfaState = dfaState;
    }

    function addDFAEdge(DFAState 'from, int tk, DFAState? to0, ATNConfigSet? cfgs) returns DFAState? {
        DFAState? to = to0;
        if to is () && cfgs !is () {
            // leading to l call, ATNConfigSet.hasSemanticContext is used as a
            // marker indicating dynamic predicate evaluation makes l edge
            // dependent on the specific input sequence, so the static edge in the
            // DFA should be omitted. The target DFAState is still created since
            // execATN has the ability to reSynchronize with the DFA state cache
            // following the predicate evaluation step.
            //
            // TJP notes: next time through the DFA, we see a pred again and eval.
            // If that gets us to a previously created (but dangling) DFA
            // state, we can continue in pure DFA mode from there.
            //
            boolean suppressEdge = cfgs.hasSemanticContext;
            cfgs.hasSemanticContext = false;
            to = self.addDFAState(cfgs, true);

            if suppressEdge {
                return to;
            }
        }
        // add the edge
        if tk < LexerATNSimulatorMinDFAEdge || tk > LexerATNSimulatorMaxDFAEdge {
            // Only track edges within the DFA bounds
            return to;
        }
        if runtimeConfig.lexerATNSimulatorDebug {
            io:println("EDGE " + 'from.toString() + " -> " + (<DFAState>to).toString() + " upon " + tk.toString());
        }
        // Go: l.atn.edgeMu.Lock(); defer l.atn.edgeMu.Unlock()
        lock {
            if 'from.getEdges() is () {
                // make room for tokens 1..n and -1 masquerading as index 0
                DFAState?[] edges = [];
                edges.setLength(LexerATNSimulatorMaxDFAEdge - LexerATNSimulatorMinDFAEdge + 1);
                'from.setEdges(edges);
            }
            'from.setIthEdge(tk - LexerATNSimulatorMinDFAEdge, to); // connect

            return to;
        }
    }

    // Add a NewDFA state if there isn't one with l set of
    // configurations already. This method also detects the first
    // configuration containing an ATN rule stop state. Later, when
    // traversing the DFA, we will know which rule to accept.
    function addDFAState(ATNConfigSet configs, boolean suppressEdge) returns DFAState {

        DFAState proposed = newDFAState(-1, configs);
        ATNConfig? firstConfigWithRuleStopState = ();

        foreach ATNConfig cfg in configs.configs {
            boolean ok = cfg.getState() is RuleStopState;

            if ok {
                firstConfigWithRuleStopState = cfg;
                break;
            }
        }
        if firstConfigWithRuleStopState !is () {
            proposed.isAcceptState = true;
            proposed.lexerActionExecutor = firstConfigWithRuleStopState.lexerActionExecutor;
            proposed.setPrediction((<ATN>self.base.atn).ruleToTokenType[(<ATNState>firstConfigWithRuleStopState.getState()).getRuleIndex()]);
        }
        DFA dfa = self.base.decisionToDFA_[self.mode];

        // Go: l.atn.stateMu.Lock(); defer l.atn.stateMu.Unlock()
        lock {
            var [existing, present] = dfa.get(proposed);
            if present {

                // This state was already present, so just return it.
                //
                proposed = <DFAState>existing;
            } else {

                // We need to add the new state
                //
                proposed.stateNumber = dfa.len();
                configs.readOnly = true;
                configs.configLookup = (); // Not needed now
                proposed.configs = configs;
                _ = dfa.put(proposed);
            }
            if !suppressEdge {
                dfa.setS0(proposed);
            }
            return proposed;
        }
    }

    function getDFA(int mode) returns DFA {
        return self.base.decisionToDFA_[mode];
    }

    // GetText returns the text [Match]ed so far for the current token.
    public function getText(CharStream input) returns string {
        // index is first lookahead char, don't include.
        return input.getTextFromInterval(newInterval(self.startIndex, input.index() - 1));
    }

    public function consume(CharStream input) {
        int curChar = input.LA(1);
        if curChar == 10 { // '\n'
            self.line += 1;
            self.charPositionInLine = 0;
        } else {
            self.charPositionInLine += 1;
        }
        input.consume();
    }

    public function getCharPositionInLine() returns int {
        return self.charPositionInLine;
    }

    public function getLine() returns int {
        return self.line;
    }

    public function getTokenName(int tt) returns string {
        if tt == -1 {
            return "EOF";
        }

        string[] sb = [];
        // sb.Grow(6)
        sb.push("'");
        sb.push(stringFromRune(toInt32(tt)));
        sb.push("'");

        return string:'join("", ...sb);
    }
}

public function newLexerATNSimulator(Lexer? recog, ATN? atn, DFA[] decisionToDFA, PredictionContextCache? sharedContextCache) returns LexerATNSimulator {
    LexerATNSimulator l = new;
    BaseATNSimulator b = new;
    b.atn = atn;
    b.sharedContextCache_ = sharedContextCache;
    l.base = b;

    l.base.decisionToDFA_ = decisionToDFA;
    l.recog = recog;

    // The current token's starting index into the character stream.
    // Shared across DFA to ATN simulation in case the ATN fails and the
    // DFA did not have a previous accept state. In l case, we use the
    // ATN-generated exception object.
    l.startIndex = -1;

    // line number 1..n within the input
    l.line = 1;

    // The index of the character relative to the beginning of the line
    // 0..n-1
    l.charPositionInLine = 0;

    l.mode = LexerDefaultMode;

    // Used during DFA/ATN exec to record the most recent accept configuration
    // info
    l.prevAccept = newSimState();

    return l;
}

function resetSimState(SimState sim) {
    sim.index = -1;
    sim.line = 0;
    sim.column = -1;
    sim.dfaState = ();
}

public class SimState {
    int index = 0;
    int line = 0;
    int column = 0;
    DFAState? dfaState = ();

    function reset() {
        resetSimState(self);
    }
}

public function newSimState() returns SimState {
    SimState s = new;
    resetSimState(s);
    return s;
}
