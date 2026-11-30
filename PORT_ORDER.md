# Port order

Go runtime files in dependency order, each with a checkbox for its porting status.

## How the order was computed

The Go files reference each other freely, cycles included, so there is no strict dependency order. The order below is greedy: at each step it takes the unported file that references the fewest package-level symbols (types, functions, variables, constants) declared in files not yet ported. Those symbols would need stubs (PORTING.md section 5, step 6). Ties go to the shorter file. The program that computed it parses the Go package with `go/ast`; it is kept in `runtime/Ballerina/experiments/deporder/` (local only) and run with `go run . <path to runtime/Go/antlr/v4>`.

The "Needs stubs for" column lists those symbols, by the Go file that declares them. It is a lower bound: a stubbed interface type also needs the methods the ported file calls on it, and method calls on structs aren't counted.

Nothing is testable against the runtime testsuite until the target, templates and runner exist and the lexer and parser paths are complete. Until then, each step is checked by `bal build` (and `bal test` for helpers).

## Bootstrap

- [x] Step 0: `Ballerina.toml` (from `go.mod`), `Package.md`, `int32.bal`, `goutil.bal`, `stubs.bal`, `tests/helpers_test.bal`. `bal build` and `bal test` pass (7 tests). 2026-11-30.

## Files

| # | Done | Go file | Lines | Needs stubs for |
|---|------|---------|-------|-----------------|
| 1 | [ ] | atn_type.go | 11 | |
| 2 | [ ] | int_stream.go | 16 | |
| 3 | [ ] | atn_deserialization_options.go | 62 | |
| 4 | [ ] | configuration.go | 214 | |
| 5 | [ ] | rule_context.go | 40 | tree.go: RuleNode |
| 6 | [ ] | file_stream.go | 67 | input_stream.go: InputStream |
| 7 | [ ] | char_stream.go | 12 | interval_set.go: Interval; token.go: Token |
| 8 | [ ] | token_source.go | 17 | common_token_factory.go: TokenFactory; token.go: Token |
| 9 | [ ] | token.go | 213 | interval_set.go: NewInterval |
| 10 | [ ] | token_stream.go | 21 | interval_set.go: Interval |
| 11 | [ ] | common_token_factory.go | 56 | interval_set.go: NewInterval |
| 12 | [ ] | dfa_serializer.go | 158 | dfa.go: DFA; dfa_state.go: DFAState |
| 13 | [ ] | interval_set.go | 330 | utils.go: intMax, intMin |
| 14 | [ ] | tokenstream_rewriter.go | 662 | |
| 15 | [ ] | input_stream.go | 157 | utils.go: intMin |
| 16 | [ ] | tree.go | 304 | parser_rule_context.go: ParserRuleContext; recognizer.go: Recognizer |
| 17 | [ ] | utils.go | 381 | prediction_context.go: PredictionContext |
| 18 | [ ] | lexer_action.go | 452 | lexer.go: Lexer |
| 19 | [ ] | lexer_action_executor.go | 173 | lexer.go: Lexer |
| 20 | [ ] | trace_listener.go | 32 | parser.go: BaseParser; parser_rule_context.go: ParserRuleContext |
| 21 | [ ] | common_token_stream.go | 450 | lexer.go: Lexer, LexerDefaultTokenChannel |
| 22 | [ ] | atn_state.go | 461 | atn.go: ATN; jcollect.go: Collectable; transition.go: Transition |
| 23 | [ ] | atn.go | 177 | ll1_analyzer.go: NewLL1Analyzer; transition.go: RuleTransition |
| 24 | [ ] | trees.go | 142 | parser.go: Parser; parser_rule_context.go: ParserRuleContext; recognizer.go: Recognizer |
| 25 | [ ] | parser_rule_context.go | 421 | errors.go: RecognitionException; recognizer.go: Recognizer |
| 26 | [ ] | jcollect.go | 684 | comparators.go: ObjEqComparator, pContextEqInst; prediction_context.go: PredictionContext |
| 27 | [ ] | semantic_context.go | 464 | comparators.go: semctxEqInst; recognizer.go: Recognizer |
| 28 | [ ] | transition.go | 439 | |
| 29 | [ ] | atn_deserializer.go | 684 | |
| 30 | [ ] | atn_config.go | 332 | prediction_context.go: PredictionContext |
| 31 | [ ] | comparators.go | 150 | dfa_state.go: DFAState; prediction_context.go: PredictionContext |
| 32 | [ ] | dfa_state.go | 170 | atn_config_set.go: ATNConfigSet, NewATNConfigSet |
| 33 | [ ] | dfa.go | 175 | atn_config_set.go: NewATNConfigSet |
| 34 | [ ] | atn_config_set.go | 301 | atn_simulator.go: BaseATNSimulator; prediction_context.go: merge |
| 35 | [ ] | prediction_mode.go | 536 | |
| 36 | [ ] | diagnostic_error_listener.go | 110 | error_listener.go: DefaultErrorListener; parser.go: Parser |
| 37 | [ ] | prediction_context.go | 727 | prediction_context_cache.go: BasePredictionContextEMPTY, PredictionContextCache |
| 38 | [ ] | prediction_context_cache.go | 48 | |
| 39 | [ ] | atn_simulator.go | 41 | |
| 40 | [ ] | ll1_analyzer.go | 219 | |
| 41 | [ ] | error_listener.go | 100 | errors.go: RecognitionException; parser.go: Parser; recognizer.go: Recognizer |
| 42 | [ ] | recognizer.go | 241 | errors.go: RecognitionException |
| 43 | [ ] | errors.go | 259 | lexer.go: Lexer; parser.go: Parser |
| 44 | [ ] | lexer.go | 426 | lexer_atn_simulator.go: ILexerATNSimulator |
| 45 | [ ] | lexer_atn_simulator.go | 677 | |
| 46 | [ ] | error_strategy.go | 702 | parser.go: Parser |
| 47 | [ ] | parser.go | 700 | parser_atn_simulator.go: ParserATNSimulator |
| 48 | [ ] | parser_atn_simulator.go | 1666 | |

## Not in the order

| Go file | Status |
|---------|--------|
| go.mod | Became `Ballerina.toml` in the bootstrap. |
| go.sum | No equivalent; Ballerina writes `Dependencies.toml`. |
| LICENSE | Not copied; the package uses the repository's LICENSE.txt. |
| antlrdoc.go | Ported into `Package.md` last, once the API it describes exists (PORTING.md section 2). |
| mutex.go, mutex_nomutex.go | Dropped; `lock` blocks instead (Q17). |
| statistics.go, nostatistics.go, stats_data.go | **OPEN Q17.** Left out of the order until decided. `utils.go`'s `isDirectory` goes with `statistics.go`. |
