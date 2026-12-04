# Port order

The plan for the whole target, then the Go runtime files in porting order, each with a checkbox for its porting status.

## Plan

Written 2026-11-30. Each phase is done when its check passes. A phase can also stop on a Java/Go disagreement found while porting (PORTING.md section 7).

| Phase | Work | Done when | Decisions needed first |
|-------|------|-----------|------------------------|
| 0 | Rules and experiments (PORTING.md) | Done. Reviews 1 to 4 triaged. | — |
| 1 | Runtime bootstrap | Done 2026-11-30 (step 0 below). | — |
| 2a | Runtime, files 1 to 40 below (about 10.3k of 14.9k lines): the files a lexer test executes, plus the ones it needs only to compile: `tree.go` and `rule_context.go` (types in `Recognizer.Sempred`/`Action` and `utils.go`), `parser_rule_context.go` (a base type that `errors.go` and the trees use) and `ll1_analyzer.go` (used by `atn.go`) | All 40 ported, `bal build` passes, and the only stubs left are parser-side symbols that a lexer test never reaches. | Q21 (before `input_stream.go`, file 12; decided 2026-12-01: drop `NewIoStream`), Q3b (before `errors.go`, `lexer.go`, `lexer_atn_simulator.go`, files 33 to 40; decided 2026-12-03: the match chain returns `int|RecognitionException`) |
| 3a | Tool, lexer part: `BallerinaTarget.java` (reserved words, escapes per Q13, file extension) and the lexer templates in `Ballerina.stg` (lexer file, class, actions, semantic predicates, serialized ATN) | `mvn install -DskipTests` passes, and a generated lexer for a sample grammar builds against the runtime. Done 2026-12-03 (D171 to D180): DLexer and the lexers in `experiments/phase3a_checks` (modes and channels, keyword names, Ballerina actions and predicates, sets with `?` and non-BMP code points, literal escapes, a 30k-int ATN and `AtnStatesSizeMoreThan65535`'s 669k-int one) print Java's tokens and errors, except K112's literal name. The parser templates are placeholders (below). | Q2 for the generated lexer (how it reaches `BaseLexer`), Q22 for keyword escaping (both decided 2026-12-03) |
| 4a | Test infra, lexer part: `Ballerina.test.stg`, `Test.bal.stg` (lexer branch), `BallerinaRunner` (Q16, Q19), `BallerinaRuntimeTests` | **Milestone M1 (Done 2026-12-04):** all 68 lexer tests pass (`CompositeLexers` 2, `LexerExec` 46 including `PositionAdjustingLexer`, `LineSeparatorLf`, `LineSeparatorCrLf`, `LargeLexer` and `AtnStatesSizeMoreThan65535`, `SemPredEvalLexer` 8, `LexerErrors` 12), with 0 `Ignore` lines. E53 (`D181`), E52 option (a′) (`D182`–`D184`), lexer `@members`/`@definitions` and `ballerina/io` (`D185`–`D186`), and the test infra (`D187`) are done. Parser test templates and `Test.bal.stg`'s parser branch are placeholders (below). | E53 (decided 2026-12-04: option (a)), E52 (decided 2026-12-04: option (a′)), lexer `@members`/`@definitions` and `ballerina/io` (decided 2026-12-04: option (a)); `sprint` for `Append` waits for phase 4b; Q14 not needed (`AtnStatesSizeMoreThan65535` passes) |
| 2b | Runtime, files 41 to 48 (about 4.6k lines). First task, before files 43 and 48: apply the lock decision (PORTING.md section 8, decided 2026-12-04) to `lexer_atn_simulator.bal` (D166) and `dfa.bal`, as locked methods on `DFA`, `DFAState` and `PredictionContextCache`, taken in the order DFA then state. Lock task done 2026-12-04 (`8c82e275f`; D166, D188 to D192): E57 showed that the DFA's state-set and the cache's locked methods lock module variables (one lock for every DFA and cache), the `DFAState` methods the state; `tests/lock_test.bal`'s two `strand` warnings are allowed (section 3.6) | All ported, `bal build` passes, `stubs.bal` is empty. | — |
| 3b | Parser templates: parser class, rule functions (`<Rule>Context\|error` with `check`, Q3a), context classes, listeners and visitors. Watch (triage of the phase 3a review, 2026-12-04): a parser rule named after a reserved word (`match`, `init`) with an action and a predicate, which exercises `dumpActions`' escaped names (R-3a-1) and the new reserved words (R-3a-3); `CustomDescriptors.MultiTokenAlternative`, the first user of `BallerinaLongRenderer` and bit 63 (R-3a-5); a Java unit test for `BallerinaTarget` (escapes, `uncap`, `BallerinaLongRenderer`, the 5000/5001 segment boundary); whether the ATN segment decoder moves into the runtime as a public function (judgment call e: Go has no such API, and a combined grammar's two decoders already have different names) | A generated parser for a sample grammar builds and parses. | Q2 for generated parsers and contexts, Q22 for field/method collisions |
| 4b | Test infra, parser part: `Test.bal.stg` parser branch (tree-shape listener), remaining `Ballerina.test.stg` actions. `Append` (three parser descriptors, each with a token label as `b`): if phase 3b renders a token label as a non-optional `antlr:Token`, `<a> + (<b>).toString()`; if as `antlr:Token?`, a module-level helper in `Test.bal.stg` that prints Go's `<nil>` for `()`; `goutil.bal`'s `sprint` stays non-public (decided 2026-12-04, triage of the phase 3a review) | **Milestone M2:** all 362 runtime tests pass, with no `Ignore` lines. | — (any skip needs your approval, Q15) |
| 5 | Wrap-up: `README.md` from `antlrdoc.go`, `doc/ballerina-target.md` and an entry in `doc/targets.md`, a CI job in `.github/workflows/hosted.yml`, and Ballerina's `Ballerina.toml` added to the version-bump steps in `doc/releasing-antlr.md`; `#` documentation comments for the public API only (agreed 2026-12-01): a separate documentation task, started from the Go comments, with a `# + param` and `# + return` line for every parameter and result (E35); internal functions keep Q9's `//` comments. The CI job runs `bal format --dry-run` only on `runtime/Ballerina`: generated files are indented with tabs (`.editorconfig` for `.stg`), which `bal format` would rewrite (review of phase 3a, judgment call b) | CI passes, `bal build` of the runtime shows no documentation warnings, and `git diff dev` touches no other target's code or templates. | — |
| 6 | Later: isolation (Q5), performance. Performance notes (review R-38to40, judgment call c; measured by the review on `de515511a`, not re-measured): on a 1 MB input that stays in the DFA, the lexer simulator took 4.3 to 4.7 s, Java's `LexerInterpreter` 0.036 s; on `DLexer`, whose start-state predicate keeps `s0` empty, about 61 to 65 s per MB against 0.7 to 1.0 s; `newInputStream` (`toCodePointInts`) 8 to 13 ms per MB; the lexer part of the `Performance` descriptors (inputs up to 17.8 KB) under 0.1 s. Two candidate `performance` deviations in `lexer_atn_simulator.bal`: drop the `lock` in `getExistingTargetState` (and `'match`), where Java takes none, and read `s.edges` into a local once instead of calling `getEdges()` and `getIthEdge`; together 4.26 s to 2.37 s on the 1 MB input. Both depend on the lock decision (R-38to40-1, E55; decided 2026-12-04). The tool evaluates `lexer.atn.segments` four times for a segmented lexer, each time building the 5000-int lists anew (`BallerinaTarget.SerializedATNAdaptor`; review of phase 3a, R-3a-5 item 4); caching them per model would save that at generation time. | Separate plan. | — |

## How the order was chosen

Decided 2026-11-30, from the third review (R3-2) with one change.

The Go files reference each other freely, cycles included, so there is no strict dependency order. The order is **layered**: base types and interfaces come before the files that embed or implement them, and pure consumers (`file_stream.go`, `dfa_serializer.go`, `diagnostic_error_listener.go`, `trace_listener.go`, `trees.go`) come after what they consume. The change from the review: `tokenstream_rewriter.go` and `prediction_mode.go` move after the lexer, because no lexer code uses them, so the lexer path is complete at file 40 (phase 2a). The order is ported **one file per task**; the review's 10 groups would be 1.8k to 3.4k lines each.

Compared with the earlier greedy order (which minimised package-level symbols to stub):
- Embedding inversions (a file ported before a type it embeds, forcing a stub of the whole base type): 3 before (`rule_context.go`, `file_stream.go`, `diagnostic_error_listener.go`), 0 now. Checked by the program below.
- Stubbed members (interface methods and fields, counted by the reviewer with `go/types`): 63 before, 36 for the layered order.
- Package-level symbols to stub (counted by the program below, a cruder measure): 35 before, 41 now, with at most 12 live at once instead of 15.
- The lexer, at file 44 of 48 before, is complete at file 40, so 68 tests can run after about 70% of the runtime.

The program that checks an order parses the Go package with `go/ast`. It is kept in `runtime/Ballerina/experiments/deporder/` (local only) and run with `go run . <path to runtime/Go/antlr/v4> =<file1.go>,<file2.go>,...`; given no order, it computes the greedy one. The "Needs stubs for" column lists the package-level symbols a file references that are declared in files not yet ported, by declaring file. It is a lower bound: a stubbed interface type also needs the methods the ported file calls on it, types reached only through return values aren't counted (for example `atn.go` needs `LL1Analyzer`, and `errors.go` needs `ParserATNSimulator`), and method calls on structs aren't counted.

Until milestone M1, each step is checked by `bal build` (and `bal test` for helpers).

## Bootstrap

- [x] Step 0: `Ballerina.toml` (from `go.mod`), `README.md`, `int32.bal`, `goutil.bal`, `stubs.bal`, `tests/helpers_test.bal`. `bal build` and `bal test` pass (7 tests). 2026-11-30.

## Files

Phase 2a: files 1 to 40. Phase 2b: files 41 to 48.

| # | Done | Go file | Lines | Needs stubs for |
|---|------|---------|-------|-----------------|
| 1 | [x] | atn_type.go | 11 | |
| 2 | [x] | int_stream.go | 16 | |
| 3 | [x] | atn_deserialization_options.go | 62 | |
| 4 | [x] | configuration.go | 214 | |
| 5 | [x] | utils.go | 381 | prediction_context.go: PredictionContext; tree.go: TerminalNode |
| 6 | [x] | interval_set.go | 330 | token.go: TokenEOF, TokenEpsilon, TokenInvalidType |
| 7 | [x] | char_stream.go | 12 | token.go: Token |
| 8 | [x] | token_source.go | 17 | common_token_factory.go: TokenFactory; token.go: Token |
| 9 | [x] | token.go | 213 | |
| 10 | [x] | token_stream.go | 21 | rule_context.go: RuleContext |
| 11 | [x] | common_token_factory.go | 56 | |
| 12 | [x] | input_stream.go | 157 | |
| 13 | [x] | file_stream.go | 67 | |
| 14 | [x] | tree.go | 304 | parser_rule_context.go: ParserRuleContext; recognizer.go: Recognizer; rule_context.go: RuleContext. Still stubbed: Recognizer |
| 15 | [x] | rule_context.go | 40 | |
| 16 | [x] | parser_rule_context.go | 421 | atn.go: ATNInvalidAltNumber; errors.go: RecognitionException; recognizer.go: Recognizer; trees.go: TreesStringTree. Still stubbed: RecognitionException (empty), Recognizer, treesStringTree |
| 17 | [x] | jcollect.go | 684 | comparators.go: ObjEqComparator, pContextEqInst; prediction_context.go: PredictionContext. Nothing left stubbed (files 22 and 25) |
| 18 | [x] | atn_state.go | 461 | atn.go: ATN; transition.go: Transition. Nothing left stubbed. Tested with file 19 (D75) |
| 19 | [x] | transition.go | 439 | semantic_context.go: NewPrecedencePredicate, NewPredicate, PrecedencePredicate, Predicate. Nothing left stubbed |
| 20 | [x] | atn.go | 177 | lexer_action.go: LexerAction; ll1_analyzer.go: NewLL1Analyzer. Still stubbed: LexerAction (empty). `nextTokens` with the real analyzer tested with file 28 (D120; the rest in D89) |
| 21 | [x] | semantic_context.go | 464 | comparators.go: semctxEqInst; recognizer.go: Recognizer. Still stubbed: Recognizer (sempred, precpred). `newAND`/`newOR` tested end to end with file 25 (D84) |
| 22 | [x] | prediction_context.go | 727 | comparators.go: pContextEqInst; prediction_context_cache.go: BasePredictionContextEMPTY, PredictionContextCache. Ported with file 23. Nothing left stubbed. Tested in D97, the comparator-dependent parts with file 25 |
| 23 | [x] | prediction_context_cache.go | 48 | comparators.go: pContextEqInst. Ported with file 22. Nothing left stubbed; tested with file 25 (D97) |
| 24 | [x] | atn_config.go | 332 | lexer_action_executor.go: LexerActionExecutor. Still stubbed: LexerActionExecutor (hash, equals). No `*Collectable` (D98) |
| 25 | [x] | comparators.go | 150 | dfa_state.go: DFAState. Nothing stubbed (`dfaStateEqInst` is an `ObjEqComparator`) |
| 26 | [x] | atn_config_set.go | 301 | atn_simulator.go: BaseATNSimulator. Nothing left stubbed. No `*Collectable` (D106). `optimizeConfigs` tested with file 27 (D117) |
| 27 | [x] | atn_simulator.go | 41 | dfa.go: DFA; dfa_state.go: NewDFAState. Ported with file 29 (`ATNSimulatorError` is a module variable built with `NewDFAState`, so a panicking stub would stop module initialization). Nothing left stubbed |
| 28 | [x] | ll1_analyzer.go | 219 | Nothing stubbed. Tested in D120 |
| 29 | [x] | dfa_state.go | 170 | lexer_action_executor.go: LexerActionExecutor. Ported with file 27, before file 28. Still stubbed: LexerActionExecutor. No `*Collectable` (D112) |
| 30 | [x] | dfa.go | 175 | dfa_serializer.go: NewDFASerializer, NewLexerDFASerializer. Nothing left stubbed: `dfa_serializer.bal` (file 31) went into the same commit. Tested in D124; the text of a DFA with states in D130 (file 31) |
| 31 | [x] | dfa_serializer.go | 158 | Nothing stubbed. Ported in `771a36daa` with file 30; finished with its D entries (D126 to D129, K25, K76; K77 closed with Go kept) and tested in D130 |
| 32 | [x] | error_listener.go | 100 | errors.go: RecognitionException; parser.go: Parser; recognizer.go: Recognizer. Still stubbed: Parser (empty), RecognitionException (empty), Recognizer (sempred, precpred). E40: the listener classes stay in `error_listener.bal`, which sorts after `dfa_state.bal`; `tests/e40_probe_test.bal` passes (D131). Tested in D133 |
| 33 | [x] | errors.go | 259 | lexer.go: Lexer; parser.go: Parser; recognizer.go: Recognizer. Still stubbed: Lexer (only `*Recognizer`), Parser (`getInterpreter` returning `IATNSimulator?` per E40, `getParserRuleContext`, `getInputStream`, `getCurrentToken`), Recognizer (`sempred`, `precpred`, `getState`, `getATN` returning `ATN?`). K84 to K87 closed with Go kept. Tested in D141 |
| 34 | [x] | recognizer.go | 241 | Nothing left stubbed. `getATN` keeps `ATN?` (D142); K88 to K91 closed with Go kept. Tested in D143 |
| 35 | [x] | lexer.go | 426 | lexer_atn_simulator.go: ILexerATNSimulator. Still stubbed: ILexerATNSimulator (all six methods; `'match` returns `int|RecognitionException`, D145). K23 applied (D145, D147); K29 and K92 to K95 closed with Go kept. Tested in D148
| 36 | [x] | lexer_action.go | 452 | Nothing stubbed. K12, K13, K25 applied (D150); K96 closed with Go kept. Tested in D151
| 37 | [x] | lexer_action_executor.go | 173 | Nothing stubbed. No `*Collectable`; in the E40 probe as a `Collectable` (D152). K4 applied (D153); K97 closed with Go kept. Tested in D155
| 38 | [x] | atn_deserializer.go | 684 | Nothing stubbed. E50: `loopEndStateIntPair.item0` is an `ATNState?` (D157); the E40 probe gained a test for each family (D158). K30 and K99 to K101 closed with Go kept (D159). Tested in D158 |
| 39 | [x] | common_token_stream.go | 450 | Nothing stubbed. Sorts after `atn_simulator.bal` (E50). K21 applied (D161); K102 to K107 closed with Go kept. Tested in D162 |
| 40 | [x] | lexer_atn_simulator.go | 677 | Nothing stubbed; the `ILexerATNSimulator` stub moved into the file. Q3b applied (D164); K108 and K109 closed with Go kept. In the E40 probe (D167). Tested in D167. Phase 2a done: the stubs left are `Parser` (parser.go) and `treesStringTree` (trees.go), which a lexer test never reaches |
| 41 | [x] | tokenstream_rewriter.go | 662 | Nothing stubbed. K22 applied (D194); K114 to K117 closed with Go kept. Tested in D197 (105 tests). Watch (done): add `BaseRewriteOperation`, `InsertBeforeOp`, `InsertAfterOp` and `ReplaceOp` to `tests/e40_probe_test.bal` as `RewriteOperation`s (review R-38to40, judgment call d, which left out `InsertAfterOp`) |
| 42 | [x] | prediction_mode.go | 536 | Nothing stubbed. K5, K118 and K119 applied (D198, D199); K36 already in `utils.bal`; K56 stays closed. No classes, so no E40 probe entry. Tested in D200 (107 tests) |
| 43 | [x] | parser.go | 700 | Stubs for files 46 to 48: `TraceListener`, `newTraceListener`; `ErrorStrategy`, `newDefaultErrorStrategy`; `ParserATNSimulator` (D204). K17, K3 and K53 applied (D202); K120 to K122 closed with Go kept. `getInterpreter` returns `IATNSimulator?` (D201); `BaseParser.base` is public. E52/E56: `Parser` redeclares nine of `Recognizer`'s methods and `ParserRuleContext` sixteen of nineteen (D203). `BaseParser` is in the E40 probe. Tested in D204 (113 tests) with an error-strategy double; at file 47, build the test parsers with `newBaseParser` |
| 44 | [x] | diagnostic_error_listener.go | 110 | Nothing stubbed. No disagreement. In the E40 probe as an `ErrorListener`. Tested in D206 (114 tests) |
| 45 | [x] | trees.go | 142 | Nothing stubbed; the `treesStringTree` stub is gone. K24 and K28 applied (D207; K28 reaches no descriptor or template); K123 closed with Go kept. No classes, so no E40 probe entry. Tested in D208 (115 tests) |
| 46 | [x] | trace_listener.go | 32 | Nothing stubbed; its stubs are gone. No disagreement. In the E40 probe as a `ParseTreeListener`. Tested in D211 (116 tests) |
| 47 | [ ] | error_strategy.go | 702 | Watch: replace the `ErrorStrategy` stub (its methods are public for now; decide `reset`'s visibility under Q2 constraint 4) and check E52/E56 redeclaration for `ErrorStrategy`; `tests/parser_test.bal` can then use `newBaseParser`. `GetErrorRecoverySet` (`error_strategy.go:621`) walks up with `ctx.GetParent().(ParserRuleContext)`, the K53 pattern. Also: K3: Java's cause on `ParseCancellationException` and the `ParseCancellationError` sentinel (Q3a) are added here (D140); K16: use `newInputMisMatchExceptionWithState` (D138); Go's type switch on the exceptions (`error_strategy.go:105`) relies on the distinct classes (D135). Add `DefaultErrorStrategy` and `BailErrorStrategy` to `tests/e40_probe_test.bal` as `ErrorStrategy`s (review R-38to40, judgment call d) |
| 48 | [ ] | parser_atn_simulator.go | 1666 | Watch: replace the `ParserATNSimulator` stub (`BaseATNSimulator base`, `reset`); `parser.bal` reads `base.atn` and `base.decisionToDFA_`. add `ParserATNSimulator` to `tests/e40_probe_test.bal` as an `IATNSimulator` (review R-31to32, judgment call a). Locks (review R-38to40, judgment call e): don't port `addDFAState` and `addDFAEdge` (Go's `atn.stateMu` and `atn.edgeMu`; Java's `synchronized (dfa.states)` and `synchronized (from)`) as `lock` statements in `ParserATNSimulator` methods that access no module variable, which lock the simulator (E55); apply the lock decision from the triage of review R-38to40 (R-38to40-1) to both simulators, so that the two simulators' `addDFAState` on one DFA, and `DFA.setPrecedenceStartState` and `addDFAEdge` on one state, exclude each other |

## Placeholder templates for phase 3b

`Ballerina.stg` keeps Go.stg's name and parameters for each of these templates, which the tool needs; each renders `BALLERINA_TARGET_TEMPLATE_NOT_PORTED_<template>` (D179), and the file templates `ParserFile`, `ListenerFile`, `BaseListenerFile`, `VisitorFile` and `BaseVisitorFile` write a header and a declaration that uses that symbol, so a generated parser, listener or visitor doesn't compile. Phase 3b ports them from Go.stg:

- Parser and rules: `Parser`, `RuleFunction`, `LeftRecursiveRuleFunction`, `CodeBlockForOuterMostAlt`, `CodeBlockForAlt`, `ExceptionClause`.
- Blocks and matching: `LL1AltBlock`, `LL1OptionalBlock`, `LL1OptionalBlockSingleAlt`, `LL1StarBlockSingleAlt`, `LL1PlusBlockSingleAlt`, `AltBlock`, `OptionalBlock`, `StarBlock`, `PlusBlock`, `Sync`, `ThrowNoViableAlt`, `InvokeRule`, `MatchToken`, `MatchSet`, `MatchNotSet`, `CommonSetStuff`, `Wildcard`, `SemPred`, `CaptureNextToken`, `CaptureNextTokenType`.
- Attribute references: `ArgRef`, `LocalRef`, `RetValueRef`, `QRetValueRef`, `TokenRef`, `LabelRef`, `ListLabelRef`, `SetAttr`, `TokenLabelType`, `InputSymbolType`, the seven `TokenPropertyRef_*`, the five `RulePropertyRef_*`, the five `ThisRulePropertyRef_*`, `NonLocalAttrRef`, `SetNonLocalAttr`, `AddToLabelList`, `labelref`, `ctx`.
- Declarations and contexts: `TokenDecl`, `TokenTypeDecl`, `TokenListDecl`, `RuleContextDecl`, `RuleContextListDecl`, `AttributeDecl`, the six `Context*GetterDecl`, `StructDecl`, `AltLabelStructDecl`, `ListenerDispatchMethod`, `VisitorDispatchMethod`, `initValue` (Go's `GoTypeMap` isn't ported).
- Left recursion (rendered into grammar actions): `recRuleAltPredicate`, `recRuleSetReturnAction`, `recRuleSetStopToken`, `recRuleAltStartAction`, `recRuleLabeledAltStartAction`, `recRuleReplaceContext`, `recRuleSetPrevCtx`.

Already real and shared with parsers: `fileHeader`, `dumpActions` (its parser branch, D177), `RuleActionFunction`, `RuleSempredFunction`, `Action`, `ArgAction`, `ActionText`, `ActionTemplate`, `TestSetInline` and its helpers, `LexerRuleContext`, `RuleContextNameSuffix`, the `Implicit*` labels, `ListLabelName`, `SerializedATN` and `SerializedATNSegments` (D180).

## Placeholder test templates for phase 4b

- `runtime-testsuite/resources/org/antlr/v4/test/runtime/helpers/Test.bal.stg`: the `<if(parserName)>` branch renders `final int notPortedParserTest = BALLERINA_TEST_DRIVER_PARSER_NOT_PORTED;`, so any parser test fails to compile cleanly until phase 4b ports the parser driver and `TreeShapeListener`.
- `runtime-testsuite/resources/org/antlr/v4/test/runtime/templates/Ballerina.test.stg`: keeps all 69 template names and parameter lists from `Go.test.stg`. Real in phase 4a (11): `writeln`, `write`, `False`, `True`, `Column`, `Text`, `TextEquals`, `PlusText`, `TokenStartColumnEquals`, `PositionAdjustingLexerDef`, `PositionAdjustingLexer`. Every other template (58 parser-side actions, listeners, and helpers) renders `BALLERINA_TEST_TEMPLATE_NOT_PORTED_<name>` until phase 4b (D187).

## Not in the order

| Go file | Status |
|---------|--------|
| go.mod | Became `Ballerina.toml` in the bootstrap. |
| go.sum | No equivalent; Ballerina writes `Dependencies.toml`. |
| LICENSE | Not copied; the package uses the repository's LICENSE.txt. |
| antlrdoc.go | Ported into `README.md` last, once the API it describes exists (PORTING.md section 2). |
| mutex.go, mutex_nomutex.go | Dropped; `lock` blocks instead (Q17). |
| statistics.go, nostatistics.go, stats_data.go | Dropped, with the stats code in `jcollect.go` and `utils.go`'s `isDirectory` (Q17, D4). |
