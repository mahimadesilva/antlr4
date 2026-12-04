# Deviation log

Moved out of PORTING.md (section 9) on 2026-12-03, so that PORTING.md stays small enough to load in every session. The text of each entry is unchanged. The entry format, and when an entry is required, are in PORTING.md section 6. Entries are numbered in sequence and never reused. Section numbers in the entries ("section 3.5", "section 2") refer to PORTING.md; K numbers are in DISAGREEMENTS.md.

---

### D1: int32.bal, Java 32-bit arithmetic helpers
- Go: n/a (Go uses `uint32` and wrapping `int` arithmetic, e.g. `runtime/Go/antlr/v4/utils.go:278-307`)
- Java: `runtime/Java/src/org/antlr/v4/runtime/misc/MurmurHash.java` (int arithmetic that wraps)
- Ballerina: `runtime/Ballerina/int32.bal` `toInt32`, `add32`, `sub32`, `mul32`, `shl32`, `ushr32`, `shr32`
- Kind: added
- Change: New file with no Go counterpart, giving Java int results on Ballerina's panicking 64-bit int. Inputs use only their low 32 bits, so the helpers never overflow.
- Reason: E1, E17, Q8 (decided 2026-11-30: Java hash values)
- Behaviour impact: none by itself; the call sites record their own java-over-go deviations (K1, K27). Tested against Java's MurmurHash values in `tests/helpers_test.bal`.

### D2: goutil.bal, Go standard library replacements
- Go: n/a (`strings.Replace`, `fmt.Sprint`, `sort.Slice`, `string(rune)`, `string([]rune)`, `math/bits.OnesCount64`, `math/bits.TrailingZeros64`)
- Java: n/a
- Ballerina: `runtime/Ballerina/goutil.bal` `replaceAll`, `sprint`, `sprintSlice`, `sortSlice`, `stringFromRune`, `stringFromRunes`, `isValidCodePoint`, `onesCount64`, `trailingZeros64`
- Kind: added
- Change: New file with no Go counterpart. Each helper reproduces the Go function's result, except `sortSlice`, which is a stable merge sort (Java's sort is stable; Go's `sort.Slice` is not).
- Reason: sections 3.1, 3.4 and 3.5; E4, E12, E19, E27, E29, E31, E32
- Behaviour impact: none. `sortSlice` orders equal elements as Java does, but its only ported caller, `DFA.sortedStates`, sorts unique state numbers (`statistics.go`'s two calls are dropped with that file, D4). `stringFromRune(s)` checks the range itself because of E32. Tested in `tests/helpers_test.bal`.

### D3: stubs.bal and tests/helpers_test.bal
- Go: n/a
- Java: n/a
- Ballerina: `runtime/Ballerina/stubs.bal`, `runtime/Ballerina/tests/helpers_test.bal`
- Kind: added
- Change: `stubs.bal` holds temporary stubs (section 5, step 6) and is emptied as files are ported. `tests/helpers_test.bal` tests D1 and D2 with `bal test`; it isn't part of the built package.
- Reason: Q10; the helpers have no Go code to compare against, so they get their own tests
- Behaviour impact: none

### D4: statistics files dropped
- Go: `runtime/Go/antlr/v4/statistics.go`, `nostatistics.go`, `stats_data.go`; the `collectStats` blocks and `stats` fields in `jcollect.go`; `isDirectory` (`utils.go:309-328`)
- Java: n/a (no counterpart)
- Ballerina: none (not ported)
- Kind: dropped
- Change: The statistics collection that Go builds only with the `antlr.stats` tag is left out, together with the code that feeds it and the one helper only it calls. Details in Q17.
- Reason: Q17, decided 2026-12-01
- Behaviour impact: none. Go's default build compiles the same code paths (`collectStats = false`). The public `Statistics` API is absent, which no generated code or test uses.

### D5: ATNDeserializationOptions field and variable renames
- Go: `runtime/Go/antlr/v4/atn_deserialization_options.go:9, 12-14` `defaultATNDeserializationOptions`, fields `readOnly`, `verifyATN`, `generateRuleBypassTransitions`
- Java: n/a
- Ballerina: `runtime/Ballerina/atn_deserialization_options.bal` `defaultATNDeserializationOptions_`, `readOnly_`, `verifyATN_`, `generateRuleBypassTransitions_`
- Kind: naming
- Change: Trailing underscore on the three fields, which clash with their getters, and on the variable, which clashes with `defaultATNDeserializationOptions()`.
- Reason: Q7, E7 (collisions)
- Behaviour impact: none (all unexported)

### D6: defaultATNDeserializationOptionsLiteral
- Go: `runtime/Go/antlr/v4/atn_deserialization_options.go:9` `ATNDeserializationOptions{true, true, false}`
- Java: n/a
- Ballerina: `runtime/Ballerina/atn_deserialization_options.bal` `defaultATNDeserializationOptionsLiteral`
- Kind: added
- Change: The package-level struct literal becomes a module function that builds the object field by field.
- Reason: section 3.5 (package-level struct literal rule), E33
- Behaviour impact: none; it runs in the module-variable phase, as Go's initializer does (E18)

### D7: field-by-field copy in newATNDeserializationOptions
- Go: `runtime/Go/antlr/v4/atn_deserialization_options.go:58` `*o = *other`
- Java: `runtime/Java/src/org/antlr/v4/runtime/atn/ATNDeserializationOptions.java:29-32` copy constructor
- Ballerina: `runtime/Ballerina/atn_deserialization_options.bal` `newATNDeserializationOptions`
- Kind: language
- Change: The struct value copy becomes three field assignments, followed by Go's `readOnly = false`.
- Reason: section 3.5 (struct value copy)
- Behaviour impact: none

### D8: newATNDeserializationOptions(()) sets verifyATN
- Go: `runtime/Go/antlr/v4/atn_deserialization_options.go:55-62` `NewATNDeserializationOptions`
- Java: `runtime/Java/src/org/antlr/v4/runtime/atn/ATNDeserializationOptions.java:24-27` `ATNDeserializationOptions()`
- Ballerina: `runtime/Ballerina/atn_deserialization_options.bal` `newATNDeserializationOptions`
- Kind: java-over-go
- Change: An `else` branch that Go lacks sets `verifyATN_ = true` when `other` is nil.
- Reason: K31
- Behaviour impact: options built from nothing verify the ATN, as in Java. No runtime caller in Go; no test.

### D9: defaultATNDeserializationOptions returns the shared instance
- Go: `runtime/Go/antlr/v4/atn_deserialization_options.go:51-53` `DefaultATNDeserializationOptions`
- Java: `runtime/Java/src/org/antlr/v4/runtime/atn/ATNDeserializationOptions.java:35-37` `getDefaultOptions`
- Ballerina: `runtime/Ballerina/atn_deserialization_options.bal` `defaultATNDeserializationOptions`
- Kind: java-over-go
- Change: Returns `defaultATNDeserializationOptions_` itself instead of a mutable copy made by `newATNDeserializationOptions`.
- Reason: K32
- Behaviour impact: setters on the result panic, as in Java. No caller in Go; no test.

### D10: setReadOnly follows makeReadOnly
- Go: `runtime/Go/antlr/v4/atn_deserialization_options.go:21-26` `SetReadOnly`
- Java: `runtime/Java/src/org/antlr/v4/runtime/atn/ATNDeserializationOptions.java:43-45` `makeReadOnly`
- Ballerina: `runtime/Ballerina/atn_deserialization_options.bal` `setReadOnly`
- Kind: java-over-go
- Change: The condition `if opts.readOnly` becomes `if self.readOnly_ && !readOnly`, so `setReadOnly(true)` never panics and a read-only object can't be made mutable.
- Reason: K33
- Behaviour impact: `setReadOnly(true)` on a read-only object no longer panics. No caller in Go; no test.

### D11: read-only panic message
- Go: `runtime/Go/antlr/v4/atn_deserialization_options.go:23, 34, 45` `"cannot mutate read only ATNDeserializationOptions"`
- Java: `runtime/Java/src/org/antlr/v4/runtime/atn/ATNDeserializationOptions.java:65-69` `throwIfReadOnly`
- Ballerina: `runtime/Ballerina/atn_deserialization_options.bal` `setReadOnly`, `setVerifyATN`, `setGenerateRuleBypassTransitions`
- Kind: java-over-go
- Change: The three panics carry Java's message `"The object is read only."`. Go's inline checks are kept rather than Java's `throwIfReadOnly` helper.
- Reason: K34
- Behaviour impact: the panic text differs from Go's. No test reaches it.

### D12: runtimeConfigLiteral
- Go: `runtime/Go/antlr/v4/configuration.go:16-18` `runtimeConfiguration{lRLoopEntryBranchOpt: true}`
- Java: n/a
- Ballerina: `runtime/Ballerina/configuration.bal` `runtimeConfigLiteral`
- Kind: added
- Change: The package-level struct literal becomes a module function that sets the one named field.
- Reason: section 3.5 (package-level struct literal rule), E33
- Behaviour impact: none

### D13: runtimeConfiguration and runtimeOption are public
- Go: `runtime/Go/antlr/v4/configuration.go:3, 20` `runtimeConfiguration`, `runtimeOption` (unexported)
- Java: n/a
- Ballerina: `runtime/Ballerina/configuration.bal` `runtimeConfiguration`, `runtimeOption`
- Kind: language
- Change: Both types are `public`, because the public `configureRuntime` and `with...` functions use them. The fields stay module-private.
- Reason: section 2 (unexported type in an exported signature)
- Behaviour impact: none; other modules can name the types but can't read or set the configuration except through the `with...` options, as in Go

### D14: IntStack methods become functions
- Go: `runtime/Go/antlr/v4/utils.go:34-50` `type IntStack []int`, `(*IntStack).Pop`, `(*IntStack).Push`
- Java: `runtime/Java/src/org/antlr/v4/runtime/misc/IntegerStack.java` (K37: no observable difference)
- Ballerina: `runtime/Ballerina/utils.bal` `IntStack`, `intStackPop`, `intStackPush`
- Kind: language
- Change: The methods on the named slice type become module functions taking the stack. `*s = (*s)[0:l]` becomes `s.pop()` and `append` becomes `s.push(e)`, which mutate the caller's array in place. `Pop`'s `(int, error)` becomes `int|error`, so `return 0, ErrEmptyStack` returns only the error.
- Reason: section 2 (named non-struct type with methods), section 3.3 (error returns)
- Behaviour impact: none. Callers write `intStackPop(s)` instead of `s.Pop()`.

### D15: BitSet.String becomes toString
- Go: `runtime/Go/antlr/v4/utils.go:189` `(*BitSet).String`
- Java: n/a (`java.util.BitSet.toString` gives the same `{1, 2}` format)
- Ballerina: `runtime/Ballerina/utils.bal` `BitSet.toString`
- Kind: naming
- Change: Renamed per Q7.
- Reason: Q7, E12
- Behaviour impact: none

### D16: MurmurHash with Java's signed 32-bit values
- Go: `runtime/Go/antlr/v4/utils.go:278-307` `murmurUpdate`, `murmurFinish`
- Java: `runtime/Java/src/org/antlr/v4/runtime/misc/MurmurHash.java` `update(int, int)`, `finish`
- Ballerina: `runtime/Ballerina/utils.bal` `murmurUpdate`, `murmurFinish`
- Kind: java-over-go
- Change: Go's `uint32` arithmetic is written with the int32.bal helpers, so the results are Java's signed values. `uint32(x)` becomes `toInt32(x)`, `*` becomes `mul32`, `<<` becomes `shl32`, Go's unsigned `>>` becomes `ushr32`, and `+` becomes `add32`. The function-local `const`s become `final int` locals (E25). Checked against Java's values in `tests/utils_test.bal`.
- Reason: K1, Q8
- Behaviour impact: hashes equal Java's, e.g. `[1]` hashes to -68075478 where Go gives 4226891818 (E1). Hash values don't reach test output directly.

### D17: BitSet.minValue returns -1 for an empty set
- Go: `runtime/Go/antlr/v4/utils.go:140` `return 2147483647`
- Java: `java.util.BitSet.nextSetBit(0)`, as Java's callers use it (K36)
- Ballerina: `runtime/Ballerina/utils.bal` `BitSet.minValue`
- Kind: java-over-go
- Change: The final `return` gives -1 instead of 2147483647.
- Reason: K36
- Behaviour impact: none through the runtime's callers, which all pass non-empty sets

### D18: tests/utils_test.bal
- Go: n/a
- Java: n/a
- Ballerina: `runtime/Ballerina/tests/utils_test.bal`
- Kind: added
- Change: `bal test` checks that the ported MurmurHash gives Java's values and that BitSet prints and compares as Java's does, until the runtime test suite can run (milestone M1). It isn't part of the built package.
- Reason: D16 and D17 depart from Go, so Go's behaviour can't serve as the check
- Behaviour impact: none

### D19: pcSliceEqual handles nil elements explicitly
- Go: `runtime/Go/antlr/v4/utils.go:375-379` `v.Equals(s2[i])`
- Java: `java.util.Arrays.equals(Object[], Object[])`, called by `ArrayPredictionContext.equals` (`ArrayPredictionContext.java:77-78`)
- Ballerina: `runtime/Ballerina/utils.bal` `pcSliceEqual`
- Kind: language
- Change: Ballerina can't call a method on `()`, so a nil `v` gets its own branch: equal to a nil `s2[i]` (as Go's nil receiver is, through `p == other`) and unequal to a non-nil one, where Go would dereference nil and crash and Java returns false. Array parents can be nil (Go `prediction_context.go:515, 519`; Java `PredictionContext.java:310, 317`).
- Reason: section 3.5 (nil); Java for the crash case
- Behaviour impact: none in practice: return states are compared first (`intSlicesEqual`), and a nil parent always goes with the `$` return state, so a nil parent is only ever compared with a nil parent

### D20: Interval.String and IntervalSet.String become toString
- Go: `runtime/Go/antlr/v4/interval_set.go:31, 227` `Interval.String`, `(*IntervalSet).String`
- Java: n/a
- Ballerina: `runtime/Ballerina/interval_set.bal` `Interval.toString`, `IntervalSet.toString`
- Kind: naming
- Change: Renamed per Q7.
- Reason: Q7, E12
- Behaviour impact: none

### D21: IntervalSet.intervals is never nil
- Go: `runtime/Go/antlr/v4/interval_set.go:46, 55, 92, 129, 148, 172, 200, 233` `intervals []Interval` and its `== nil` tests
- Java: `runtime/Java/src/org/antlr/v4/runtime/misc/IntervalSet.java` `intervals` (always a list; `isNil()` means empty)
- Ballerina: `runtime/Ballerina/interval_set.bal` `IntervalSet.intervals`
- Kind: java-over-go
- Change: The field is a non-optional `Interval[]` that starts as `[]`, and each Go `== nil` / `!= nil` test becomes a length test. Under K19, `StringVerbose` must test for an empty set; in every other method nil and empty already behave the same. `getIntervals()` returns `[]` where Go returns nil, and no Go code calls it.
- Reason: K19; avoids the field-narrowing copies that `Interval[]?` would need in every method (E22)
- Behaviour impact: a set whose last interval was removed prints `{}`, as in Java; Go's slice is then empty but not nil, so Go indexed an empty name list and panicked (K19)

### D22: Java's Interval helpers on Interval
- Go: n/a (`runtime/Go/antlr/v4/interval_set.go:12-42` has only `Contains`, `String`, `Length`)
- Java: `runtime/Java/src/org/antlr/v4/runtime/misc/Interval.java` `equals`, `startsBeforeDisjoint`, `startsAfterDisjoint`, `disjoint`, `adjacent`, `union`
- Ballerina: `runtime/Ballerina/interval_set.bal` `Interval.'equals`, `startsBeforeDisjoint`, `startsAfterDisjoint`, `disjoint`, `adjacent`, `union`
- Kind: added
- Change: Six module-private methods that Java's `add` algorithm uses (D23), each rewritten for Go's half-open intervals (Java's `[a, b]` is `[Start, Stop)` with `Stop = b+1`); the Java expression is kept in a comment where it changed.
- Reason: K19
- Behaviour impact: none by themselves

### D23: addInterval is Java's IntervalSet.add
- Go: `runtime/Go/antlr/v4/interval_set.go:91-126` `addInterval`
- Java: `runtime/Java/src/org/antlr/v4/runtime/misc/IntervalSet.java` `add(Interval)`
- Ballerina: `runtime/Ballerina/interval_set.bal` `IntervalSet.addInterval`
- Kind: java-over-go
- Change: The body is Java's algorithm and comments (Go's are dropped with its code). Java skips an empty interval, returns on an equal one, merges with every following neighbour it touches, and inserts before the first interval it precedes. Java's `ListIterator` calls become index operations: `iter.set` → `self.intervals[k] = ...`, `iter.remove` → `remove(k + 1)`, and `iter.add` → a splice through `slice` and spread. Go merged at most one neighbour.
- Reason: K19
- Behaviour impact: sets built by many `add` calls match Java's; checked in `tests/interval_set_test.bal` (D30)

### D24: removeRange is Java's subtract for one interval
- Go: `runtime/Go/antlr/v4/interval_set.go:169-197` `removeRange`
- Java: `runtime/Java/src/org/antlr/v4/runtime/misc/IntervalSet.java` `subtract(IntervalSet, IntervalSet)`
- Ballerina: `runtime/Ballerina/interval_set.bal` `IntervalSet.removeRange`
- Kind: java-over-go
- Change: An empty or reversed interval (`v.stop <= v.'start`) returns at once, as Java's `subtract` does for an empty right-hand set; Go corrupted the set (review R-2to11-1). Go's single-element shortcut to `removeOne` and its nil test stay; the loop is Java's `subtract` loop for a single right-hand interval (its `rightI++` becomes `return`), with Java's comments. A split inserts the right part **after** the left (Go inserted it before), through a `slice`/spread splice. Java's `complement(min, max)` is `of(min, max).subtract(this)`, so Go's `complement`, which calls `removeRange` once per interval, now gives Java's result.
- Reason: K19
- Behaviour impact: `complement` (used by `ll1_analyzer.go:199` for `~` sets) matches Java; Go could leave intervals unsorted or skip removals. Checked in D30's tests.

### D25: removeOne splits as Java's remove does
- Go: `runtime/Go/antlr/v4/interval_set.go:216-221` (the `v < ki.Stop-1` branch); also line 208
- Java: `runtime/Java/src/org/antlr/v4/runtime/misc/IntervalSet.java` `remove(int)` ("if in middle a..x..b, split interval")
- Ballerina: `runtime/Ballerina/interval_set.bal` `IntervalSet.removeOne`
- Kind: java-over-go
- Change: The branch sets `[Start, v)` and adds `[v+1, Stop)` through `addInterval`, as Java does. Go wrote `ki.Start` on a copy (lost) and inserted the left part before the unchanged original; its `// i.intervals.splice(k, 0, x)` comment is dropped with that code. The deletion splice at line 208, `append(i.intervals[0:k], i.intervals[k+1:]...)`, becomes `self.intervals.remove(k)`, the same behaviour (review R-2to11-5).
- Reason: K19 (section 3.5, `Interval` row)
- Behaviour impact: removing a middle element works; Go left it in the set

### D26: display fixes in StringVerbose, toCharString and elementName
- Go: `runtime/Go/antlr/v4/interval_set.go:233, 249, 318-330`
- Java: `runtime/Java/src/org/antlr/v4/runtime/misc/IntervalSet.java` `toString(boolean)`, `elementName(Vocabulary, int)`; `runtime/Java/src/org/antlr/v4/runtime/VocabularyImpl.java:156-175` `getDisplayName`
- Ballerina: `runtime/Ballerina/interval_set.bal` `stringVerbose`, `toCharString`, `elementName`
- Kind: java-over-go
- Change: `stringVerbose` tests for an empty set (D21). `toCharString` starts with no names, where Go's `make([]string, len)` put empty strings first. `elementName` falls back as `getDisplayName` does: literal name, then symbolic name (each only when in range and not `""`, Go's stand-in for null), then the number. Go indexed `symbolicNames[a]` unchecked.
- Reason: K19
- Behaviour impact: expected-token names for a token with no name print its number, as in Java, where Go printed `""` or panicked (e.g. on `GetExpectedTokenNames`, `Go.test.stg:84`, which passes nil symbolic names)

### D27: braces counted by elements
- Go: `runtime/Go/antlr/v4/interval_set.go:275, 297` `len(names) > 1`
- Java: `runtime/Java/src/org/antlr/v4/runtime/misc/IntervalSet.java` `toString(boolean)` `this.size()>1`
- Ballerina: `runtime/Ballerina/interval_set.bal` `toCharString`, `toIndexString`
- Kind: java-over-go
- Change: The condition is `self.length() > 1` (elements), not the number of names (intervals). `toTokenString` already counted elements and is unchanged.
- Reason: K38
- Behaviour impact: a set holding one range prints `{1..5}` as in Java, where Go printed `1..5`

### D28: read-only checks
- Go: `runtime/Go/antlr/v4/interval_set.go:91, 169, 199` (no check)
- Java: `runtime/Java/src/org/antlr/v4/runtime/misc/IntervalSet.java` `add(int)`, `add(Interval)`, `remove(int)`
- Ballerina: `runtime/Ballerina/interval_set.bal` `addInterval`, `removeRange`, `removeOne`
- Kind: java-over-go
- Change: Each starts with `if self.readOnly { panic error("can't alter readonly IntervalSet"); }`, which covers every mutator (`addOne`, `addRange`, `addSet` and `complement` go through them).
- Reason: K39
- Behaviour impact: changing a cached read-only set panics, as Java throws; no known caller does it

### D29: toCharString code points
- Go: `runtime/Go/antlr/v4/interval_set.go:260, 267, 269` `sb.WriteRune(rune(v.Start))`
- Java: `runtime/Java/src/org/antlr/v4/runtime/misc/IntervalSet.java` `toString(boolean)` `appendCodePoint(a)`
- Ballerina: `runtime/Ballerina/interval_set.bal` `toCharString`
- Kind: language
- Change: `stringFromRune`, which gives Go's U+FFFD for an invalid code point (section 3.4). Java writes a lone surrogate for U+D800 to U+DFFF and throws for a negative value or one above U+10FFFF (e.g. a range starting at EOF).
- Reason: section 3.4 (`string(r)` rule), E4, E32
- Behaviour impact: only for sets printed as characters (`elemsAreChar`), which no Go caller requests

### D30: tests/interval_set_test.bal
- Go: n/a
- Java: `runtime/Ballerina/experiments/ref/IvsCheck.java` (local only) printed the expected values
- Ballerina: `runtime/Ballerina/tests/interval_set_test.bal`
- Kind: added
- Change: 43 checks (34, plus 9 added after review R-2to11-1 and R-2to11-10) of adding, merging, complementing, removing, printing (indexes, characters, token names) and the read-only error, each against the output of Java's `IntervalSet` for the same operations.
- Reason: D23 to D28 replace Go's algorithms, so Go can't serve as the check
- Behaviour impact: none (not part of the built package)

### D31: Token.String becomes toString
- Go: `runtime/Go/antlr/v4/token.go:39, 142` `Token.String`, `(*BaseToken).String`
- Java: n/a
- Ballerina: `runtime/Ballerina/token.bal` `Token.toString`, `BaseToken.toString`, `CommonToken.toString`
- Kind: naming
- Change: Renamed per Q7.
- Reason: Q7, E12
- Behaviour impact: none

### D32: token text keeps Java's null
- Go: `runtime/Go/antlr/v4/token.go:51, 107-120, 142-150, 211` `text string`, `GetText`, `String`, `clone`
- Java: `runtime/Java/src/org/antlr/v4/runtime/CommonToken.java` `text`, `getText`, `toString(Recognizer)`, `CommonToken(Token)`
- Ballerina: `runtime/Ballerina/token.bal` `BaseToken.text`, `getText`, `toString`, `CommonToken.clone`
- Kind: java-over-go
- Change: `text` is `string?`, with `()` for Java's null and Go's unset `""`. `getText()` returns any set text, even `""`, and returns `""` (Go's API type) where Java returns null. `toString()` prints `<no text>` only when no text is set and there is no input stream, which is when Java's `getText()` is null, and `''` for an empty text. `clone()` copies the field rather than the computed text.
- Reason: K41
- Behaviour impact: a token whose text was set to `""` prints `''` and returns `""`, as in Java; Go printed `<no text>` and returned the input text. Checked in `tests/token_test.bal` (D33).

### D33: tests/token_test.bal
- Go: n/a
- Java: `runtime/Ballerina/experiments/ref/TokCheck.java` (local only) printed the expected values
- Ballerina: `runtime/Ballerina/tests/token_test.bal`
- Kind: added
- Change: 16 checks of `CommonToken.toString()` (input text, escapes, EOF, channel, no input, empty text, copies, a token source's line and column, and `CommonTokenFactory.create` with no text, `""`, a text and `copyText`) against Java's `CommonToken`, plus 2 checks of the stored text, using a small fake `CharStream` and `TokenSource` until `input_stream.go` and `lexer.go` are ported. The 7 factory and edge cases were added after review R-2to11-10.
- Reason: D32 departs from Go, and the token format is what the lexer tests print
- Behaviour impact: none (not part of the built package)

### D34: TokenFactory.create takes a nullable text
- Go: `runtime/Go/antlr/v4/common_token_factory.go:9, 36, 42` `Create(..., text string, ...)`, `if text != ""`
- Java: `runtime/Java/src/org/antlr/v4/runtime/CommonTokenFactory.java` `create(..., String text, ...)`, `if ( text!=null )`
- Ballerina: `runtime/Ballerina/common_token_factory.bal` `TokenFactory.create`, `CommonTokenFactory.create`
- Kind: java-over-go
- Change: `text` is `string?` and the test is `text !is ()`, so a lexer that passes `""` as the text gets an empty token text, as in Java, and a lexer that passes `()` (Java's null) gets the input's text. The lexer side (passing `()` where Java passes null, e.g. `emitEOF`, `lexer.go:321`) comes with K23 when `lexer.go` is ported.
- Reason: K41 and K23 (decided: follow Java); the factory is the step between them
- Behaviour impact: none until the lexer passes `""` deliberately; then tokens keep their empty text as in Java

### D35: NewIoStream not ported
- Go: `runtime/Go/antlr/v4/input_stream.go:19-45` `NewIoStream`
- Java: `runtime/Java/src/org/antlr/v4/runtime/CharStreams.java` `fromStream`, `fromReader`, `fromChannel`
- Ballerina: none (a comment in `runtime/Ballerina/input_stream.bal` marks the place)
- Kind: dropped
- Change: The `io.Reader` constructor is left out; callers read their input as a string and use `newInputStream`.
- Reason: Q21 (decided 2026-12-01)
- Behaviour impact: none for generated code or tests, which never call it; the public function is absent

### D36: InputStream renames
- Go: `runtime/Go/antlr/v4/input_stream.go:14, 16, 155` fields `index`, `size`; `(*InputStream).String`
- Java: n/a
- Ballerina: `runtime/Ballerina/input_stream.bal` `index_`, `size_`, `toString`
- Kind: naming
- Change: Trailing underscore on the two fields, which clash with the `index()` and `size()` methods; `String` becomes `toString`. (Not a rename, but noted here: `data` stays Go's `[]rune` as an `int[]` of code points, never a `string`, because `getCodePoint` is quadratic on non-BMP text, E37; `getText` and `toString` convert with `stringFromRunes`.) The local `is` in `newInputStream` is quoted (`'is`, a keyword).
- Reason: Q7, E7 (collisions), E12
- Behaviour impact: none

### D37: getTextFromTokens uses character positions
- Go: `runtime/Go/antlr/v4/input_stream.go:140` `NewInterval(start.GetTokenIndex(), stop.GetTokenIndex())`
- Java: n/a (Java's `CharStream` has only `getText(Interval)`; the fix follows the method's own comment and K26)
- Ballerina: `runtime/Ballerina/input_stream.bal` `InputStream.getTextFromTokens`
- Kind: java-over-go
- Change: The interval is `start.getStart()` to `stop.getStop()`, the first and last characters of the two tokens, instead of their token indexes.
- Reason: K26
- Behaviour impact: returns the text the comment promises; Go returned the characters at the tokens' index numbers. Checked in D39's test.

### D38: source name of a string stream
- Go: `runtime/Go/antlr/v4/input_stream.go:51, 150-152` `name: "<empty>"`, `GetSourceName`
- Java: `runtime/Java/src/org/antlr/v4/runtime/CodePointCharStream.java` and `ANTLRInputStream.java` `getSourceName` (name, or `IntStream.UNKNOWN_SOURCE_NAME` when null or empty)
- Ballerina: `runtime/Ballerina/input_stream.bal` `InputStream.getSourceName`, `newInputStream`
- Kind: java-over-go
- Change: `getSourceName()` returns the name, or `"<unknown>"` when it is empty, instead of the fixed `"Obtained from string"`. `newInputStream` leaves the name empty (Java's null) instead of `"<empty>"`, so a string stream reports Java's `"<unknown>"`. `FileStream` sets its own name and overrides the method anyway (`file_stream.go:65`).
- Reason: K26 (the constructor change is part of following Java's result; flagged 2026-12-01, as D34 was)
- Behaviour impact: `getSourceName()` on a string stream gives `"<unknown>"`, as in Java

### D39: tests/input_stream_test.bal
- Go: n/a
- Java: `runtime/Ballerina/experiments/ref/IsCheck.java` (local only) printed the expected values
- Ballerina: `runtime/Ballerina/tests/input_stream_test.bal`
- Kind: added
- Change: 30 checks (17, plus 13 for an empty input, seeking back, a large negative `LA` and a reversed `getText`, added after review R-12to13-3) of `LA`, `consume`, `seek`, `getText`, `getSourceName`, `toString` and `getTextFromTokens` against Java's `CodePointCharStream`, on three code points of which the middle one (U+1F600) is outside the BMP, so code-point indexing is tested.
- Reason: D37 and D38 depart from Go, and the stream's indexing decides every token position the lexer tests print
- Behaviour impact: none (not part of the built package)

### D40: newFileStream reads with io:fileReadString
(Superseded 2026-12-04 by D181: `io:fileReadString` rewrites line ends, E53.)
- Go: `runtime/Go/antlr/v4/file_stream.go:21-62` `NewFileStream` (`os.Open`, deferred `Close`, `Stat`, the `ReadRune` loop)
- Java: `runtime/Java/src/org/antlr/v4/runtime/CharStreams.java` `fromFileName`
- Ballerina: `runtime/Ballerina/file_stream.bal` `newFileStream`
- Kind: java-over-go
- Change: One `io:fileReadString(fileName)` call replaces opening, stat-ing, closing and the per-rune read loop; its `io:Error` is returned as Go returns `os.Open`'s and `Stat`'s errors. The result type is `FileStream|error` for Go's `(*FileStream, error)`. The rest (the struct literal, the name and filename fields, the size) follows Go.
- Reason: K43, K44 (decided 2026-12-01: follow Java), E36
- Behaviour impact: malformed UTF-8 gives one U+FFFD per malformed sequence and a failed read is an error, as in Java; Go gave one U+FFFD per byte and silently kept a partial text. The name stays the string the caller passed, as in Go; Java's `fromFileName` uses `Path.toString()`, which on Windows rewrites `/` as `\` (not logged as a K entry: platform-dependent, and no test prints source names). Checked in D41's test.

### D41: tests/file_stream_test.bal
- Go: n/a
- Java: the expected code points are Java's `CharStreams.fromFileName` results from the Q21 review (PORTING_REVIEW_Q21.md), re-checked in E36
- Ballerina: `runtime/Ballerina/tests/file_stream_test.bal`
- Kind: added
- Change: Writes small files to a temporary directory, removed after each read (review R-12to13-3), and checks an empty file, a non-BMP character, three malformed sequences (K43), a BOM, the source name and a missing file (K44). It imports `ballerina/file`, so `Dependencies.toml` now lists `file`, `os` and `time` with `scope = "testOnly"`, besides `io`, which `file_stream.bal` needs.
- Reason: D40 departs from Go
- Behaviour impact: none (not part of the built package)

### D42: TerminalNodeImpl.String becomes toString
- Go: `runtime/Go/antlr/v4/tree.go:167` `(*TerminalNodeImpl).String`
- Java: n/a
- Ballerina: `runtime/Ballerina/tree.bal` `TerminalNodeImpl.toString`, `ErrorNodeImpl.toString`
- Kind: naming
- Change: Renamed per Q7; `ErrorNodeImpl` delegates it, as Go promotes it.
- Reason: Q7, E12
- Behaviour impact: none

### D43: TerminalNode and ErrorNode are distinct
- Go: `runtime/Go/antlr/v4/tree.go:39-48` `TerminalNode`, `ErrorNode`
- Java: n/a (Java's interfaces are nominal)
- Ballerina: `runtime/Ballerina/tree.bal` `TerminalNode`, `ErrorNode`
- Kind: language
- Change: Both object types are `distinct`, so `is TerminalNode` and `is ErrorNode` (the walkers' type switches) test membership by inclusion, not by members. Go's `errorNode()` marker is kept as a non-public method. The hierarchy is a chain (`ErrorNode` includes `TerminalNode`, which includes the non-distinct `ParseTree`), so there is no diamond (E11).
- Reason: Q6, E2e, E38
- Behaviour impact: none; a rule context can't pass as a terminal node by having the same methods

### D44: BaseParseTreeVisitor follows Java's AbstractParseTreeVisitor
- Go: `runtime/Go/antlr/v4/tree.go:57-64` `BaseParseTreeVisitor`
- Java: `runtime/Java/src/org/antlr/v4/runtime/tree/AbstractParseTreeVisitor.java`
- Ballerina: `runtime/Ballerina/tree.bal` `BaseParseTreeVisitor`
- Kind: java-over-go
- Change: A new public field `virt` (`ParseTreeVisitor?`) names the most-derived visitor; `visit` and `visitChildren` pass it, or `self` when it is unset, to `accept`, where Go passed the embedded base. `visitChildren` is Java's loop instead of Go's `return nil`, and Java's hooks `defaultResult`, `aggregateResult` and `shouldVisitNextChild` are added as public methods with Java's default bodies and comments; `visitTerminal` and `visitErrorNode` return `defaultResult()`. The hooks are called on `self`, so a derived visitor can't override them yet; that, and how generated visitors set `virt`, are decided with Q2.
- Reason: K27, K45
- Behaviour impact: a visitor's inherited `visit` reaches its own `visit<Rule>` methods, and `visitChildren` returns the last child's result, as in Java; in Go both ended at the base and returned nil. No test uses a visitor. Checked in `tests/tree_test.bal` (D47).

### D45: TerminalNodeImpl.setParent accepts nil
- Go: `runtime/Go/antlr/v4/tree.go:139-141` `(*TerminalNodeImpl).SetParent`
- Java: `runtime/Java/src/org/antlr/v4/runtime/tree/TerminalNodeImpl.java` `setParent`
- Ballerina: `runtime/Ballerina/tree.bal` `TerminalNodeImpl.setParent`
- Kind: java-over-go
- Change: A nil argument sets the parent to `()`; otherwise the argument is cast to `RuleContext`, as in Go. Go's type assertion panicked on nil.
- Reason: K46
- Behaviour impact: none through the runtime: Go never calls it on a terminal node, and the one Ballerina caller, `copyFrom` (D52), always passes a context. Checked in D47's test.

### D46: IterativeParseTreeWalker's embedded walker and loop
- Go: `runtime/Go/antlr/v4/tree.go:248-304` `IterativeParseTreeWalker`, `NewIterativeParseTreeWalker`, `Walk`
- Java: n/a
- Ballerina: `runtime/Ballerina/tree.bal` `IterativeParseTreeWalker`
- Kind: language
- Change: The embedded `*ParseTreeWalker` becomes `ParseTreeWalker base = new;` instead of Go's nil, because `new(IterativeParseTreeWalker)` leaves it nil and Go then calls `EnterRule`/`ExitRule` on the nil pointer, which works only because those methods don't read the receiver; Ballerina can't call a method on `()`. The outer loop tests `currentNode !== ()` and casts where it calls methods, because the inner loop assigns `currentNode` (E39).
- Reason: section 3.2 (Pattern 1), E39
- Behaviour impact: none

### D47: tests/tree_test.bal
- Go: n/a
- Java: `runtime/Ballerina/experiments/ref/TreeCheck.java` (local only) printed the expected values
- Ballerina: `runtime/Ballerina/tests/tree_test.bal`
- Kind: added
- Change: Checks of terminal and error nodes (text, `<EOF>`, source interval, a nil symbol, `setParent(())`, the distinct type tests, and, added after review R-14to21-9, `getChildren` and the `setChildren` panic) and of the visitor (dispatch to a derived visitor through `virt`, `visitChildren`'s last-child result, a rule with no children, the base visitor's nil results) against Java's `TerminalNodeImpl`, `ErrorNodeImpl` and `AbstractParseTreeVisitor`. A small `FakeRuleNode` stands in for `ParserRuleContext` until `parser_rule_context.go` is ported. The walkers are left for that file's test, since they need real rule contexts.
- Reason: D44 and D45 depart from Go, and a terminal node's text is what parse-tree tests print
- Behaviour impact: none (not part of the built package)

### D48: String(ruleNames, stop) becomes toString(ruleNames, stop)
- Go: `runtime/Go/antlr/v4/rule_context.go:39` `RuleContext.String`, `runtime/Go/antlr/v4/parser_rule_context.go:324` `(*BaseParserRuleContext).String`
- Java: `runtime/Java/src/org/antlr/v4/runtime/RuleContext.java` `toString(List<String>, RuleContext)`
- Ballerina: `runtime/Ballerina/rule_context.bal` `RuleContext.toString`, `runtime/Ballerina/parser_rule_context.bal` `BaseParserRuleContext.toString`, `BaseInterpreterRuleContext.toString`
- Kind: naming
- Change: Renamed per Q7, with the same parameters (`string[]? ruleNames`, `RuleContext? stop`).
- Reason: Q7, E30
- Behaviour impact: none; `value:toString` and `io:println` ignore it (E30)

### D49: getChild(ctxType, i) becomes getTypedChild
- Go: `runtime/Go/antlr/v4/parser_rule_context.go:258` `(*BaseParserRuleContext).getChild`
- Java: n/a
- Ballerina: `runtime/Ballerina/parser_rule_context.bal` `BaseParserRuleContext.getTypedChild`, `BaseInterpreterRuleContext.getTypedChild`
- Kind: naming
- Change: Renamed per Q7, since it clashes with `getChild(i)` once the first letter is lower-cased.
- Reason: Q7, E7 (collisions)
- Behaviour impact: none (module-private)

### D50: BaseParserRuleContext hands out its most-derived context
- Go: `runtime/Go/antlr/v4/parser_rule_context.go:151, 159, 191, 195, 199, 255, 326` (`prc`)
- Java: `runtime/Java/src/org/antlr/v4/runtime/ParserRuleContext.java`, `RuleContext.java` (`this`)
- Ballerina: `runtime/Ballerina/parser_rule_context.bal` `BaseParserRuleContext.virt`, `virtOrSelf`, `addTokenNode`, `addErrorNode`, `copyFrom`, `toStringTree`, `getRuleContext`, `accept`, `getPayload`, `toString`; `newBaseInterpreterRuleContext`
- Kind: java-over-go
- Change: A new public field `virt` (`ParserRuleContext?`) and a module-private helper `virtOrSelf()`, which returns `virt` when set, else `self`. Every place where Go hands out `prc` uses it: the parent of a new terminal or error node (and of the error nodes `copyFrom` copies, D52), the tree passed to `treesStringTree`, the results of `getRuleContext` and `getPayload`, the context passed to `visitChildren`, and the first context `toString` walks from. `newBaseInterpreterRuleContext` sets `virt` to the new interpreter context, as Java's `this` would be. Generated contexts must set `virt` before they call `copyFrom` or add children; how they do it is decided with Q2.
- Reason: K47 (decided 2026-12-02); K24 is fixed by the same field once `trees.go` is ported
- Behaviour impact: a node's parent, a context's payload and its rule context are the generated context itself, as in Java, so identity tests (`===`, the tree-shape check in every parser test) hold. Go's test driver got the same result by comparing struct addresses. Checked in D59's test.

### D51: initBaseParserRuleContext stores the given invoking state
- Go: `runtime/Go/antlr/v4/parser_rule_context.go:56-60` `InitBaseParserRuleContext`
- Java: `runtime/Java/src/org/antlr/v4/runtime/RuleContext.java` `RuleContext(RuleContext, int)`
- Ballerina: `runtime/Ballerina/parser_rule_context.bal` `initBaseParserRuleContext`
- Kind: java-over-go
- Change: `prc.invokingState = invokingStateNumber` replaces Go's `if parent == nil { -1 } else { invokingStateNumber }`. Go's comment ("If parent is nil, b should be -1") is kept.
- Reason: K48 (decided 2026-12-02)
- Behaviour impact: none through generated code, which passes -1 with a nil parent; a direct call with a nil parent and another state keeps that state, as in Java. Checked in D59's test.

### D52: copyFrom copies error nodes
- Go: `runtime/Go/antlr/v4/parser_rule_context.go:85-92` `CopyFrom`
- Java: `runtime/Java/src/org/antlr/v4/runtime/ParserRuleContext.java` `copyFrom`
- Ballerina: `runtime/Ballerina/parser_rule_context.bal` `BaseParserRuleContext.copyFrom`
- Kind: java-over-go
- Change: The body is Java's, with its comments: when the source has children, the target gets a new list holding the source's error nodes, each reparented to the target (`virtOrSelf()`, D50) and added through `addTerminalNodeChild`. When the source has none, `children` is left alone, where Go set it to nil.
- Reason: K15
- Behaviour impact: error nodes added before an alternative label is chosen stay in the tree, as in Java (probably the cause of Go's `ParseTrees/ExtraTokensAndAltLabels` skip, Q15). Checked in D59's test.

### D53: getChild checks both bounds
- Go: `runtime/Go/antlr/v4/parser_rule_context.go:163-169` `GetChild`
- Java: `runtime/Java/src/org/antlr/v4/runtime/ParserRuleContext.java` `getChild(int)`
- Ballerina: `runtime/Ballerina/parser_rule_context.bal` `BaseParserRuleContext.getChild`
- Kind: java-over-go
- Change: The condition is `i >= 0 && i < children.length()`, where Go tested `len(children) >= i` and so indexed out of range for `i == len` or a negative `i`.
- Reason: K2
- Behaviour impact: an out-of-range index returns `()`, as in Java, where Go panicked. Checked in D59's test.

### D54: getChildOfType uses a subtype test
- Go: `runtime/Go/antlr/v4/parser_rule_context.go:171-188` `GetChildOfType` (`reflect.TypeOf(child) == childType`)
- Java: `runtime/Java/src/org/antlr/v4/runtime/ParserRuleContext.java` `getChild(Class, int)` (`isInstance`)
- Ballerina: `runtime/Ballerina/parser_rule_context.bal` `BaseParserRuleContext.getChildOfType`
- Kind: java-over-go
- Change: `childType` is a `typedesc<RuleContext>?`, and a child matches when `value:ensureType(child, childType)` succeeds, i.e. when it is a subtype, where Go tested the exact type.
- Reason: Q20, E8, E21
- Behaviour impact: a child of a subclass of the requested type matches, as in Java. Nothing in the runtime or Go.stg calls it.

### D55: getSourceInterval for a missing or earlier stop token
- Go: `runtime/Go/antlr/v4/parser_rule_context.go:310-316` `GetSourceInterval`
- Java: `runtime/Java/src/org/antlr/v4/runtime/ParserRuleContext.java` `getSourceInterval`
- Ballerina: `runtime/Ballerina/parser_rule_context.bal` `BaseParserRuleContext.getSourceInterval`
- Kind: java-over-go
- Change: Java's body: no start token gives `TreeInvalidInterval`; no stop token, or a stop token before the start token, gives the empty interval `start..start-1`; otherwise `start..stop`. Go returned `TreeInvalidInterval` whenever either token was missing.
- Reason: K18
- Behaviour impact: rules that match nothing report an empty interval at their start, as in Java. Checked in D59's test.

### D56: removeLastChild on an empty list panics
- Go: `runtime/Go/antlr/v4/parser_rule_context.go:141-145` `RemoveLastChild`
- Java: `runtime/Java/src/org/antlr/v4/runtime/ParserRuleContext.java` `removeLastChild`
- Ballerina: `runtime/Ballerina/parser_rule_context.bal` `BaseParserRuleContext.removeLastChild`
- Kind: java-over-go
- Change: The test is only for nil, as in Java, so `pop()` on an empty list panics; Go also tested `len > 0` and did nothing.
- Reason: K50 (decided 2026-12-02)
- Behaviour impact: none through `EnterOuterAlt`, which always has a child to remove. Checked in D59's test.

### D57: addTokenNode and addErrorNode return the node object types
- Go: `runtime/Go/antlr/v4/parser_rule_context.go:17-18, 147, 156` `AddTokenNode(token Token) *TerminalNodeImpl`, `AddErrorNode(badToken Token) *ErrorNodeImpl`
- Java: `runtime/Java/src/org/antlr/v4/runtime/Parser.java` `createTerminalNode`, `createErrorNode` (return `TerminalNode`, `ErrorNode`)
- Ballerina: `runtime/Ballerina/parser_rule_context.bal` `ParserRuleContext.addTokenNode`, `addErrorNode` (and the two classes' implementations)
- Kind: language
- Change: The results are `TerminalNode` and `ErrorNode` instead of the classes `TerminalNodeImpl` and `ErrorNodeImpl`. The bodies still build the concrete classes.
- Reason: E40 (section 3.5 rule added 2026-12-02)
- Behaviour impact: none; Go's callers (`parser.go:162, 195, 423, 431`) ignore the node or only pass it on to a listener. A caller that needs the class must cast.

### D58: getChildren returns an empty list for nil children
- Go: `runtime/Go/antlr/v4/parser_rule_context.go:81-83` `GetChildren`; `runtime/Go/antlr/v4/tree.go:19, 123-125` `Tree.GetChildren`, `(*TerminalNodeImpl).GetChildren`
- Java: n/a (Java exposes the `children` field, which can be null)
- Ballerina: `runtime/Ballerina/parser_rule_context.bal` `BaseParserRuleContext.getChildren`, `BaseInterpreterRuleContext.getChildren`; `runtime/Ballerina/tree.bal` `Tree.getChildren`, `TerminalNodeImpl.getChildren`, `ErrorNodeImpl.getChildren`
- Kind: language
- Change: `Tree.getChildren()` returns a non-optional `Tree[]`. `BaseParserRuleContext` returns `self.children ?: []` (the field stays `Tree[]?`, since Go tests it for nil), and `TerminalNodeImpl` returns `[]`; Go returned a nil slice in both. (Extended after review R-14to21-5.)
- Reason: section 3.5 (nil slices); Go's only callers range over the result (Go.stg:982, 999, 1024), which treats nil and empty alike
- Behaviour impact: none

### D59: tests/parser_rule_context_test.bal
- Go: n/a
- Java: `runtime/Ballerina/experiments/ref/PrcCheck.java` (local only) printed the expected values
- Ballerina: `runtime/Ballerina/tests/parser_rule_context_test.bal`
- Kind: added
- Change: Checks of `toString` with and without rule names and stop contexts (including Java's trailing space before a stop context), a root's invoking state, `getText`, `getChild` bounds, `getToken`/`getTokens`, `getSourceInterval`, `copyFrom`, `removeLastChild`, `getTypedRuleContext(s)`, the recursive and iterative walkers, and, with a derived context that sets `virt`, that nodes, payload and rule context are the derived context. Added after review R-14to21-9: interpreter contexts built from a nil root (K55, D87), walks over several subtrees and over `()`, `getChildOfType` (D54), `copyFrom` onto a context that has children, and `addChild(())` (K49). Expected values from Java's `ParserRuleContext`, `InterpreterRuleContext` and walkers.
- Reason: D50 to D56 depart from Go, and the walkers' order and `toString` text reach test output
- Behaviour impact: none (not part of the built package)

### D60: jcollect collections without generics
- Go: `runtime/Go/antlr/v4/jcollect.go:15-23, 116-397` `Collectable[T]`, `Comparator[T]`, `JStore[T, C]`, `entry[K, V]`, `JMap[K, V, C]`
- Java: n/a (Java uses `Array2DHashSet`, `FlexibleHashMap` and `HashMap` with `EqualityComparator`)
- Ballerina: `runtime/Ballerina/jcollect.bal` `Collectable`, `Comparator`, `JStore`, `entry`, `JMap`
- Kind: language
- Change: The type parameters are dropped: values, keys and comparator arguments are `any`, Go's `(T, bool)` results are `[any, boolean]` tuples, and callers cast. Buckets are `map<any[]>` (`map<entry[]>` for `JMap`) keyed by `hash.toString()`. `Collectable.equals` takes `Collectable?`, since Go's interface argument can hold a nil pointer (`utils.go:376`). `Comparator.Equals2`'s unnamed parameters take the implementations' names `o1`, `o2`. Also (review R-14to21-5): `JPCMap.store`, a pointer in Go, is a non-optional `JMap` initialised with `new`, since `newJPCMap` always sets it; `dHash` keeps Go's 64-bit `k1.cachedHash*31 + k2.cachedHash`, which can't overflow for 32-bit hashes and is used only as a bucket key in `JPCMap2`, which Go never constructs.
- Reason: Q4, E5b
- Behaviour impact: none. `values()`, `each()` and `sortedSlice()` see buckets in Ballerina's insertion order where Go's map order is random; callers whose output depends on that order are checked when they are ported (section 3.5).

### D61: statistics code left out of jcollect
- Go: `runtime/Go/antlr/v4/jcollect.go` every `if collectStats { ... }` block, the `stats *JStatRec` fields, the `runtime/debug` import, and the locals `hClash`, which only the stats blocks read
- Java: n/a
- Ballerina: `runtime/Ballerina/jcollect.bal`
- Kind: dropped
- Change: Left out as Q17 decides. `JPCMap.Put` keeps only the `else` body of its stats `if` (a new map with `PredictionContextCacheCollection`, `"map entry"`). The constructors keep their `cType` and `desc` parameters, now unused.
- Reason: Q17, D4
- Behaviour impact: none (Go's default build compiles the same paths)

### D62: JStore and JMap len fields renamed
- Go: `runtime/Go/antlr/v4/jcollect.go:118, 276` field `len`
- Java: n/a
- Ballerina: `runtime/Ballerina/jcollect.bal` `JStore.len_`, `JMap.len_`
- Kind: naming
- Change: Trailing underscore, because the field clashes with the `len()` method once `Len` is lower-cased. E7's list of clashes missed these two (generic types). `VisitRecord.len` has no such method and keeps its name.
- Reason: Q7, E7 (collisions)
- Behaviour impact: none (unexported)

### D63: JMap.put overwrites and clear resets the length
- Go: `runtime/Go/antlr/v4/jcollect.go:300-339, 395-397` `JMap.Put`, `JMap.Clear`
- Java: `java.util.HashMap.put`, `clear`
- Ballerina: `runtime/Ballerina/jcollect.bal` `JMap.put`, `JMap.clear`
- Kind: java-over-go
- Change: For an existing key, `put` stores the new value (the key object stays) and still returns the old value with `true`. `clear` also sets `len_` to 0.
- Reason: K27
- Behaviour impact: a second `put` for an equal key replaces the value, as in Java; Go kept the first. Go's callers only `Put` after a failed `Get`, except `JPCMap.Put`'s inner map (the merge cache), whose repeated values would be equal. Checked in D66's test.

### D64: JMap.delete removes by index
- Go: `runtime/Go/antlr/v4/jcollect.go:388` `m.store[kh] = append(m.store[kh][:i], m.store[kh][i+1:]...)`
- Java: n/a
- Ballerina: `runtime/Ballerina/jcollect.bal` `JMap.delete`
- Kind: language
- Change: The splice becomes `bucket.remove(i)`, which removes the element from the bucket array in place. When the bucket is then empty, its key is deleted from the map (`removeIfHasKey`), where Go leaves an empty slice; `JStore.remove` (D81) does the same (review R-14to21-1).
- Reason: section 3.5 (splices are recorded); without the deletion, a value put back later under the same hash would return to the bucket's old place in Ballerina's insertion-ordered map instead of going last, which broke D85's order
- Behaviour impact: none in Go's terms (Go's map order is random); `values()` order stays insertion order. Checked in D66's test.

### D65: VisitRecord, its pool and the package-level literals
- Go: `runtime/Go/antlr/v4/jcollect.go:47, 581-684` `CollectionDescriptors`, `VisitRecord`, `VisitList`, `visitListPool`, `NewVisitRecord`, `Release`
- Java: `java.util.IdentityHashMap`, as `ATNSimulator.getCachedContext` uses it
- Ballerina: `runtime/Ballerina/jcollect.bal` `collectionDescriptorsLiteral`, `VisitRecord`, `VisitList`, `visitListPoolLiteral`, `newVisitRecord`
- Kind: language
- Change: `VisitRecord.store`, Go's `map[*PredictionContext]*PredictionContext`, is a `map<PredictionContext?>` keyed by the key's `id` field (section 3.5, `map[*X]Y`); `prediction_context.go` must give every context a distinct `id` (stubbed until then). `VisitList.cache`, a `container/list`, is a `VisitRecord[]` used as a queue (`push`, `shift`), and its `lock RWMutex` field is dropped: the two places that locked it use `lock { }` statements over the same regions. `Release` sets `store` to `{}` rather than nil. `CollectionDescriptors` and `visitListPool` are built by `<var>Literal()` functions, each descriptor in its own `do { }` block. Also (review R-14to21-5): `NewVisitRecord`'s `defer visitListPool.lock.Unlock()` (`jcollect.go:605`) is covered by the `lock { }` statement, which releases on every exit; `VisitRecord.get` and `put` take a non-optional key, where Go's map accepts a nil pointer (the only caller, `getCachedBasePredictionContext`, passes contexts).
- Reason: section 3.5 (identity maps, `container/list`, package-level struct literals), Q17 (mutexes)
- Behaviour impact: none. A `Put` on a released record works instead of panicking on Go's nil map; nothing does that.

### D66: tests/jcollect_test.bal
- Go: n/a
- Java: `runtime/Ballerina/experiments/ref/CollCheck.java` (local only) printed the expected values
- Ballerina: `runtime/Ballerina/tests/jcollect_test.bal`
- Kind: added
- Change: Checks of `JMap` (put, overwrite, get, delete, clear) and `JStore` (put returning the existing value, contains, values, sortedSlice) with colliding keys, against Java's `HashMap` and `Array2DHashSet`, and of `VisitRecord` as an identity map reused through the pool. Added after review R-14to21-1 and R-14to21-9: emptied buckets are deleted by `JStore.remove` and `JMap.delete` (a value put back goes last), `JStore.get` on a miss, `each`, `newJStore(())`, and two records reused through the pool in order. `visitRecordIsAnIdentityMap` uses two equal but distinct prediction contexts (changed when `prediction_context.go` replaced the stub, file 22).
- Reason: D63 departs from Go
- Behaviour impact: none (not part of the built package)

### D67: concrete ATN state classes are distinct
- Go: `runtime/Go/antlr/v4/atn_state.go:185-461` `BasicState`, `BasicBlockStartState`, `BlockEndState`, `RuleStopState`, `RuleStartState`, `PlusLoopbackState`, `PlusBlockStartState`, `StarBlockStartState`, `StarLoopbackState`, `StarLoopEntryState`, `LoopEndState`, `TokensStartState`
- Java: n/a (Java's classes are nominal)
- Ballerina: `runtime/Ballerina/atn_state.bal`, the same twelve classes
- Kind: language
- Change: Each is a `distinct class`. Go tests them with `x.(*T)` and type switches (`atn_deserializer.go:484-535`, `ll1_analyzer.go`, the simulators), and several have identical members (`BasicState`, `RuleStopState`, `StarLoopbackState`; `PlusLoopbackState`, `TokensStartState`; `BasicBlockStartState`, `StarBlockStartState`), so plain classes would pass each other's tests. The object types `ATNState`, `DecisionState` and `BlockStartState` stay non-distinct: their members already tell them apart, and each class includes only one of them (no diamond, E11). The base classes `BaseATNState`, `BaseDecisionState` and `BaseBlockStartState` are never type-tested and stay plain.
- Reason: Q6, E41 (section 3.5 rule added 2026-12-03)
- Behaviour impact: none; type tests give Go's results

### D68: addTransition follows Java
- Go: `runtime/Go/antlr/v4/atn_state.go:152-183` `(*BaseATNState).AddTransition`
- Java: `runtime/Java/src/org/antlr/v4/runtime/atn/ATNState.java` `addTransition(int, Transition)`
- Ballerina: `runtime/Ballerina/atn_state.bal` `BaseATNState.addTransition`
- Kind: java-over-go
- Change: The mixed-transitions warning goes to stderr (`io:fprint(io:stderr, ...)`), where Go wrote it to `os.Stdin`. Java's duplicate check is live code: a transition to the same target state with an equal label, or an epsilon transition to the same target as an existing epsilon one, is not added. Go's commented-out version of the check and its TODO are dropped with it; the TODO on the insertion splice stays.
- Reason: K7
- Behaviour impact: duplicate transitions are skipped and the warning reaches stderr, as in Java. A valid serialized ATN produces neither (Java's test runs would show the warning in their expected errors otherwise).

### D69: concrete decision states start with decision -1
- Go: `runtime/Go/antlr/v4/atn_state.go:277-288, 346-355, 366-377, 386-397, 420-430, 452-461`
- Java: `runtime/Java/src/org/antlr/v4/runtime/atn/DecisionState.java` `decision = -1`
- Ballerina: `runtime/Ballerina/atn_state.bal` `newBasicBlockStartState`, `newPlusLoopbackState`, `newPlusBlockStartState`, `newStarBlockStartState`, `newStarLoopEntryState`, `newTokensStartState`
- Kind: java-over-go
- Change: Each sets `decision = -1` (marked `// K51`), where Go's literal left it at 0.
- Reason: K51 (decided 2026-12-03)
- Behaviour impact: only for a corrupt serialized ATN, which `verifyATN` now rejects as Java does

### D70: getEndState returns ATNState
- Go: `runtime/Go/antlr/v4/atn_state.go:243, 265` `getEndState() *BlockEndState`
- Java: n/a (Java reads the `endState` field)
- Ballerina: `runtime/Ballerina/atn_state.bal` `BlockStartState.getEndState` and its implementations
- Kind: language
- Change: The result type is `ATNState?` instead of the class `BlockEndState`; callers that need the class cast. Since review R-14to21-3, `setEndState` (`atn_state.go:244, 269`) also takes `ATNState?` and stores `<BlockEndState?>b`, so a non-`BlockEndState` panics as Go's static type would forbid; the field keeps the class type.
- Reason: E40 (section 3.5 rule, broadened 2026-12-03 to parameters)
- Behaviour impact: none

### D71: ATN state String becomes toString
- Go: `runtime/Go/antlr/v4/atn_state.go:56, 136` `ATNState.String`, `(*BaseATNState).String`
- Java: n/a
- Ballerina: `runtime/Ballerina/atn_state.bal` `ATNState.toString` and every implementation
- Kind: naming
- Change: Renamed per Q7.
- Reason: Q7, E12
- Behaviour impact: none

### D72: transition insertion splice
- Go: `runtime/Go/antlr/v4/atn_state.go:177` `append(as.transitions[:index], append([]Transition{trans}, as.transitions[index:]...)...)`
- Java: `ATNState.addTransition` `transitions.add(index, e)`
- Ballerina: `runtime/Ballerina/atn_state.bal` `BaseATNState.addTransition`
- Kind: language
- Change: The splice becomes `[...transitions.slice(0, index), trans, ...transitions.slice(index)]`, which builds a new array. Go's inner `append` also copies the tail before the outer one writes it back, so the result is the same insertion.
- Reason: section 3.5 (splices are recorded)
- Behaviour impact: none

### D73: transition classes are distinct, String becomes toString
- Go: `runtime/Go/antlr/v4/transition.go:133-439` the ten concrete transition structs and their `String` methods
- Java: n/a
- Ballerina: `runtime/Ballerina/transition.bal` `AtomTransition`, `RuleTransition`, `EpsilonTransition`, `RangeTransition`, `PredicateTransition`, `ActionTransition`, `SetTransition`, `NotSetTransition`, `WildcardTransition`, `PrecedencePredicateTransition`
- Kind: language
- Change: Each is a `distinct class`, since Go tests them with `t.(*RuleTransition)` and the like, and `SetTransition` and `WildcardTransition` have identical members, so plain classes would pass each other's tests (`NotSetTransition`, which embeds `SetTransition`, differs by its `base` field). `AbstractPredicateTransition` stays a non-distinct object type: its marker method already tells it apart. The nine `String` methods (`RuleTransition` has none) become `toString` (Q7).
- Reason: Q6, E41, Q7, E12
- Behaviour impact: none; a `NotSetTransition` is not a `SetTransition`, as in Go (Java's `instanceof` would say it is, but no Go caller tests for `*SetTransition`)

### D74: transition constructors reject a nil target
- Go: `runtime/Go/antlr/v4/transition.go:137-427` the concrete `New...Transition` functions and `NewBasePredicateTransition`
- Java: `runtime/Java/src/org/antlr/v4/runtime/atn/Transition.java` `Transition(ATNState)`
- Ballerina: `runtime/Ballerina/transition.bal` the same constructors
- Kind: java-over-go
- Change: Each starts with `if target is () { panic error("target cannot be nil."); }` (marked `// K52`), Go's message from `NewBaseTransition`; Go's literals accepted nil.
- Reason: K52 (decided 2026-12-03)
- Behaviour impact: only for a corrupt serialized ATN or direct use, which now fails at construction as in Java. Checked in D75's test.

### D75: tests/atn_state_test.bal
- Go: n/a
- Java: `runtime/Ballerina/experiments/ref/AtnStateCheck.java` (local only) printed the expected values
- Ballerina: `runtime/Ballerina/tests/atn_state_test.bal`
- Kind: added
- Change: Checks of `addTransition` (duplicate epsilon, atom and equal-label range transitions, insertion at an index, the epsilon-only flag), state equality and text, the decision numbers and state types of new states, the distinct type tests, and every transition's text (including a non-BMP range), epsilon flag, serialization type, label and `matches` results, plus a nil target, against Java's classes. Added after review R-14to21-8: the distinct transition tests (`SetTransition` vs `WildcardTransition`, `NotSetTransition` not a `SetTransition`, the predicate marker), a non-BMP range match, a `NotSetTransition` with a nil set, and a rule transition with a nil start or follow state.
- Reason: D68, D69 and D74 depart from Go, and D67 and D73 change how type tests work
- Behaviour impact: none (not part of the built package)

### D76: RangeTransition.toString code points
- Go: `runtime/Go/antlr/v4/transition.go:241-249` `sb.WriteRune(rune(t.start))`
- Java: `runtime/Java/src/org/antlr/v4/runtime/atn/RangeTransition.java` `toString` `appendCodePoint(from)`
- Ballerina: `runtime/Ballerina/transition.bal` `RangeTransition.toString`
- Kind: language
- Change: `stringFromRune`, which gives Go's U+FFFD for an invalid code point (section 3.4). Java writes a lone surrogate for U+D800 to U+DFFF and throws for a negative value or one above U+10FFFF.
- Reason: section 3.4 (`string(r)` rule), E4, E32
- Behaviour impact: only in debug text for a range that holds surrogates or EOF

### D77: ATN's state fields use the ATNState object type
- Go: `runtime/Go/antlr/v4/atn.go:37-45` `modeNameToStartState map[string]*TokensStartState`, `modeToStartState []*TokensStartState`, `ruleToStartState []*RuleStartState`, `ruleToStopState []*RuleStopState`
- Java: `runtime/Java/src/org/antlr/v4/runtime/atn/ATN.java` (the same fields, typed with the classes)
- Ballerina: `runtime/Ballerina/atn.bal` `ATN.modeNameToStartState` (`map<ATNState>`), `modeToStartState`, `ruleToStartState`, `ruleToStopState` (`ATNState?[]`)
- Kind: language
- Change: The four fields hold `ATNState` instead of the concrete state classes; `atn_deserializer.go` and the other users cast to the class where Go reads its own fields. The slices are `?[]` because Go fills them by index after `make` (section 3.5); `lexerActions` is `LexerAction?[]` for the same reason, and `states` is `ATNState?[]` because Go stores nil states.
- Reason: E40, second case (section 3.5 rule added 2026-12-03)
- Behaviour impact: none

### D78: ATN's mutexes become lock statements
- Go: `runtime/Go/antlr/v4/atn.go:57-59, 83-93` fields `mu Mutex`, `stateMu RWMutex`, `edgeMu RWMutex`; `NextTokensNoContext`
- Java: `ATN.nextTokens(ATNState)` (not synchronized)
- Ballerina: `runtime/Ballerina/atn.bal` `ATN`, `nextTokensNoContext`
- Kind: language
- Change: The three mutex fields are dropped. `NextTokensNoContext`'s `a.mu.Lock()` with its deferred `Unlock()` becomes a `lock { }` over the whole body; `stateMu` and `edgeMu` become `lock` statements where their users (`dfa.go`, the simulators) take them. The body declares `iset` without a value and assigns it in both branches, because Ballerina can't assign a field through the cast that Go's `iset.readOnly = true` would need on an `IntervalSet?`.
- Reason: Q17 (mutexes), E42
- Behaviour impact: none (the test driver runs single-threaded)

### D79: getExpectedTokens stops at a missing parent
- Go: `runtime/Go/antlr/v4/atn.go:169` `ctx = ctx.GetParent().(RuleContext)`
- Java: `runtime/Java/src/org/antlr/v4/runtime/atn/ATN.java` `getExpectedTokens` `ctx = ctx.parent`
- Ballerina: `runtime/Ballerina/atn.bal` `ATN.getExpectedTokens`
- Kind: java-over-go
- Change: `ctx = <RuleContext?>ctx.getParent()`, so a nil parent ends the loop, where Go's assertion panicked. The parameter is renamed `ctx0`, since the body assigns it (section 2).
- Reason: K53 (decided 2026-12-03)
- Behaviour impact: only for a context built directly with a nil parent and an invoking state `>= 0` (possible since K48); generated code never builds one. Checked in `tests/atn_test.bal` (D89), with the next-token sets cached on the states so that no `LL1Analyzer` runs.

### D80: semantic context classes are distinct; String and Hash placement
- Go: `runtime/Go/antlr/v4/semantic_context.go:62-464` `Predicate`, `PrecedencePredicate`, `AND`, `OR`; their `String` methods; `(*OR).Hash` (line 316)
- Java: n/a
- Ballerina: `runtime/Ballerina/semantic_context.bal` the same four classes
- Kind: language
- Change: Each is a `distinct class`, since Go tests them with `a.(*AND)`, `other.(*Predicate)` and the like, and `AND` and `OR` have identical members. `String` becomes `toString` (Q7). Go declares `(*OR).Hash` among `AND`'s methods; it moves into the `OR` class, the only place a method can go.
- Reason: Q6, E41 (section 3.5 rule), Q7, E12
- Behaviour impact: none

### D81: filterPrecedencePredicates removes what it returns
- Go: `runtime/Go/antlr/v4/semantic_context.go:178-189` `PrecedencePredicatefilterPrecedencePredicates`
- Java: `runtime/Java/src/org/antlr/v4/runtime/atn/SemanticContext.java` `filterPrecedencePredicates` (`iterator.remove()`)
- Ballerina: `runtime/Ballerina/semantic_context.bal` `precedencePredicatefilterPrecedencePredicates`; `runtime/Ballerina/jcollect.bal` `JStore.remove`
- Kind: java-over-go
- Change: After collecting the precedence predicates, the function removes each from the store, as Java's iterator does, so `NewAND`/`NewOR` keep only the reduced one. Go's `JStore` has no removal, so a module-private `JStore.remove` is added, built like `JMap.delete`.
- Reason: K20
- Behaviour impact: an AND or OR holds one precedence predicate (the lowest or highest), as in Java; Go kept all the original precedence predicates (putting the reduced one back was a no-op, since it was already in the set), which changes what is evaluated and printed. Checked in D84's test with a test comparator; `newAND`/`newOR` end to end with comparators.go (file 25).

### D82: AND and OR compare lengths and print as Java does
- Go: `runtime/Go/antlr/v4/semantic_context.go:240-254, 324-336, 390-403, 452-464` `Equals`, `String`
- Java: `SemanticContext.java` `AND.equals`, `OR.equals` (`Arrays.equals`), `toString` (`Utils.join(..., "&&")`, `"||"`)
- Ballerina: `runtime/Ballerina/semantic_context.bal` `AND.'equals`, `AND.toString`, `OR.'equals`, `OR.toString`
- Kind: java-over-go
- Change: `'equals` returns false when the operand counts differ, before Go's element loop (Go indexed past the end of a shorter list or ignored extra operands). `toString` joins the operands' text with `&&` or `||`, as Java does; Go built `"&& a&& b"` and returned only its first three characters.
- Reason: K20
- Behaviour impact: ANDs and ORs of different lengths are unequal, and their text is Java's (`{1:2}?&&{3>=prec}?`). Checked in D84's test.

### D83: PrecedencePredicate.hash gives Java's 32-bit value
- Go: `runtime/Go/antlr/v4/semantic_context.go:168-172` `(*PrecedencePredicate).Hash` (`uint32` arithmetic)
- Java: `SemanticContext.java` `PrecedencePredicate.hashCode` (`31 * 1 + precedence`, `int`)
- Ballerina: `runtime/Ballerina/semantic_context.bal` `PrecedencePredicate.hash`
- Kind: java-over-go
- Change: `add32(mul32(31, h), toInt32(precedence))`, giving Java's signed result where Go's `uint32` gave its unsigned form.
- Reason: Q8 (Java's 32-bit results for `31*h + x` hashes; K27 lists other such hashes, not this one)
- Behaviour impact: none visible (hashes don't reach output); `PrecedencePredicate(-40)` hashes to -9 as in Java. Checked in D84's test.

### D84: tests/semantic_context_test.bal
- Go: n/a
- Java: `runtime/Ballerina/experiments/ref/SemCtxCheck.java` (local only) printed the expected values
- Ballerina: `runtime/Ballerina/tests/semantic_context_test.bal`
- Kind: added
- Change: Checks of `Predicate` and `PrecedencePredicate` hashes (including a negative and the largest precedence), equality, text and `compareTo` against Java's. Added after review R-14to21-9 (judgment call g): `precedencePredicatefilterPrecedencePredicates` with `JStore.remove` (D81) and the order after the reduced predicate is put back (D85), `AND`/`OR` equality of different lengths, their text (D82), the distinct classes (D80), and the fast paths of `and()`/`or()`, using a test comparator in place of the stubbed `semctxEqInst`. Added with comparators.go (file 25): `newAND` and `newOR` end to end with `semctxEqInst` (precedence-only ANDs and ORs, the filter keeping the lowest or highest, duplicates, text), against the same Java run; the stand-in test comparator was removed.
- Reason: D81 to D83 depart from Go
- Behaviour impact: none (not part of the built package)

### D85: AND and OR keep their operands in insertion order
- Go: `runtime/Go/antlr/v4/semantic_context.go:230, 379` `operands.Values()` (random map order)
- Java: `SemanticContext.java` `AND(a, b)`, `OR(a, b)` (`HashSet` order)
- Ballerina: `runtime/Ballerina/semantic_context.bal` `newAND`, `newOR`
- Kind: language
- Change: None in the code: `JStore.values()` returns `a`'s operands, then `b`'s, then the reduced precedence predicate, in that order (which needed the emptied-bucket deletion in `JStore.remove`, review R-14to21-1). Recorded because it differs from Java's hash order.
- Reason: K54 (decided 2026-12-03: insertion order)
- Behaviour impact: which predicate an AND or OR evaluates first, and its text, can differ from Java's; no descriptor can see it (K54). Equality and hashing of ANDs and ORs depend on operand order, so `and(p1, p2)` and `and(p2, p1)` are unequal here, where Java's hash order usually makes them equal; that can only reduce deduplication of configurations and DFA states, not change results (review R-14to21-6). Revisit at milestone M2 if a parser test differs.

### D86: IterativeParseTreeWalker.walk accepts nil
- Go: `runtime/Go/antlr/v4/tree.go:257` `Walk(listener ParseTreeListener, t Tree)`
- Java: `runtime/Java/src/org/antlr/v4/runtime/tree/IterativeParseTreeWalker.java` `walk`
- Ballerina: `runtime/Ballerina/tree.bal` `IterativeParseTreeWalker.walk`
- Kind: language
- Change: The tree parameter is `Tree?`, as Go's interface parameter can be nil; a nil tree visits nothing, as in Go and Java. (It was a non-optional `Tree` until review R-14to21-4.) `ParseTreeWalker.walk` keeps `Tree`: Go and Java both fail on nil there.
- Reason: section 3.5 (nil interfaces)
- Behaviour impact: none. Checked in D59's test.

### D87: newBaseInterpreterRuleContext takes any parent context
- Go: `runtime/Go/antlr/v4/parser_rule_context.go:412` `NewBaseInterpreterRuleContext(parent BaseInterpreterRuleContext, ...)`
- Java: `runtime/Java/src/org/antlr/v4/runtime/InterpreterRuleContext.java` `InterpreterRuleContext(ParserRuleContext, int, int)`
- Ballerina: `runtime/Ballerina/parser_rule_context.bal` `newBaseInterpreterRuleContext`
- Kind: java-over-go
- Change: The parent is `ParserRuleContext?`, so a root interpreter context (nil parent) can be built, as in Java; Go's by-value struct parameter could be neither nil nor another kind of context.
- Reason: K55 (decided 2026-12-03)
- Behaviour impact: none in Go's callers (there are none). Checked in D59's test.

### D88: ATN.removeState can lengthen the state list
- Go: `runtime/Go/antlr/v4/atn.go:114-116` `a.states[state.GetStateNumber()] = nil`
- Java: `runtime/Java/src/org/antlr/v4/runtime/atn/ATN.java` `removeState` (`states.set(...)`)
- Ballerina: `runtime/Ballerina/atn.bal` `ATN.removeState`
- Kind: language
- Change: None in the code. Because `states` is `ATNState?[]`, whose filler value is `()`, assigning past the end lengthens the array (E5b, E16) where Go panics with an index out of range and Java throws. A negative index still panics.
- Reason: review R-14to21-2; recorded rather than guarded, since the method is module-private and nothing in Go calls it
- Behaviour impact: none (no caller); `atn_deserializer.go`, if ported with Java's `generateRuleBypassTransitions` path, passes states that are in the list

### D89: tests/atn_test.bal
- Go: n/a
- Java: `runtime/Ballerina/experiments/ref/AtnCheck.java` (local only) printed the expected values
- Ballerina: `runtime/Ballerina/tests/atn_test.bal`
- Kind: added
- Change: Checks of `getExpectedTokens` (with and without contexts, through a rule transition's follow state, a context with a nil parent (K53, D79), no epsilon, a bad state number), `addState` (including nil), `defineDecisionState`, `getDecisionState` and `removeState` against Java's `ATN`. The next-token sets are cached on the states first, so no `LL1Analyzer` (still a stub) runs (review R-14to21-9, judgment call g).
- Reason: D79 departs from Go
- Behaviour impact: none (not part of the built package)

### D90: the empty context's hash is computed before BasePredictionContextEMPTY
- Go: `runtime/Go/antlr/v4/prediction_context.go:12-17` `_emptyPredictionContextHash`, `func init()`
- Java: `runtime/Java/src/org/antlr/v4/runtime/atn/PredictionContext.java` `calculateEmptyHashCode`
- Ballerina: `runtime/Ballerina/prediction_context.bal` `_emptyPredictionContextHash`
- Kind: java-over-go
- Change: The two statements of Go's `init()` become the variable's initializer, `murmurFinish(murmurInit(1), 0)`, and `init()` is kept as a comment. The module has no `init()` function.
- Reason: K10, E43 (the compiler runs this initializer before `BasePredictionContextEMPTY`'s, which reads it through `calculateEmptyHash()`)
- Behaviour impact: `BasePredictionContextEMPTY.hash()` is Java's 1364076727, where Go's was 0, so hashes of every context built on it match Java's. Checked in D97's test.

### D91: prediction contexts are numbered
- Go: n/a (`runtime/Go/antlr/v4/jcollect.go:582` keys `VisitRecord` by pointer)
- Java: `runtime/Java/src/org/antlr/v4/runtime/atn/PredictionContext.java` `globalNodeCount`, `id`
- Ballerina: `runtime/Ballerina/prediction_context.bal` `PredictionContext.id`, `predictionContextNextId`, `nextPredictionContextId`; the constructors and `basePredictionContextEMPTYLiteral`
- Kind: added
- Change: A module-private field `id` and a module counter starting at 0, read and incremented under `lock`, as Java's `AtomicInteger`. Every constructor (`newEmptyPredictionContext`, `newBaseSingletonPredictionContext`, `newArrayPredictionContext`) and the `BasePredictionContextEMPTY` literal assign the next number; a field default can't do it (E43). Go's unused `BasePredictionContextglobalNodeCount` and `BasePredictionContextid` are kept verbatim and still unused (K6).
- Reason: section 3.5 (`map[*X]Y`), D65
- Behaviour impact: none; `VisitRecord` keeps equal contexts apart, as Go's pointer keys do. Checked in D66's and D97's tests.

### D92: basePredictionContextEMPTYLiteral and the cache's JMap
- Go: `runtime/Go/antlr/v4/prediction_context_cache.go:3-7, 13-20` `BasePredictionContextEMPTY`, `PredictionContextCache.cache`
- Java: n/a
- Ballerina: `runtime/Ballerina/prediction_context_cache.bal` `basePredictionContextEMPTYLiteral`, `PredictionContextCache.cache`
- Kind: added
- Change: The package-level struct literal becomes a module function that sets the three named fields (and the id, D91). `PredictionContextCache.cache`, a pointer in Go, is a non-optional `JMap` initialised with `new`, since `NewPredictionContextCache` always sets it (as `JPCMap.store`, D60).
- Reason: section 3.5 (package-level struct literals, nil), E33
- Behaviour impact: none

### D93: PredictionContext.String becomes toString
- Go: `runtime/Go/antlr/v4/prediction_context.go:222` `(*PredictionContext).String`
- Java: n/a
- Ballerina: `runtime/Ballerina/prediction_context.bal` `PredictionContext.toString`
- Kind: naming
- Change: Renamed per Q7. (`Type` is quoted as `'type`, per section 2.)
- Reason: Q7, E12
- Behaviour impact: none

### D94: an array context prints each parent
- Go: `runtime/Go/antlr/v4/prediction_context.go:259-263` `if !p.parents[i].isEmpty() { ... } else { s = s + "nil" }`
- Java: `runtime/Java/src/org/antlr/v4/runtime/atn/ArrayPredictionContext.java` `toString`
- Ballerina: `runtime/Ballerina/prediction_context.bal` `PredictionContext.toString`
- Kind: java-over-go
- Change: The test is for a nil parent, which prints `null`; any other parent prints after a space, `$` included. Go printed `nil` with no space for the empty parent. The text is built in a `string[]` and joined (section 3.4).
- Reason: K25
- Behaviour impact: `[5 $, $]` where Go printed `[5nil, $]`; only in trace and debug output. Checked in D97's test.

### D95: the empty context merges as a singleton
- Go: `runtime/Go/antlr/v4/prediction_context.go:324, 345-355, 96-98, 670-677` `merge`, `convertToArray`, `NewArrayPredictionContext`, `combineCommonParents`
- Java: `runtime/Java/src/org/antlr/v4/runtime/atn/PredictionContext.java` `merge`, `calculateHashCode(PredictionContext[], int[])`, `combineCommonParents`; `ArrayPredictionContext(SingletonPredictionContext)`
- Ballerina: `runtime/Ballerina/prediction_context.bal` `merge`, `convertToArray`, `newArrayPredictionContext`, `combineCommonParents`
- Kind: java-over-go
- Change: `merge` sends a pair of contexts that are each a singleton or the empty context to `mergeSingletons`, whose `mergeRoot` handles `$`. `convertToArray` turns `$` into `[$]` with a nil parent, as it does a singleton, instead of an array with no elements. `newArrayPredictionContext` hashes a nil parent as 0 instead of calling `hash()` on it. `combineCommonParents` leaves nil parents nil instead of putting them in the `JStore`. Each place is marked `// K58`.
- Reason: K58 (decided 2026-12-03)
- Behaviour impact: full-context merges keep `$`: `merge($, x)` gives `[x, $]` and `merge($, [x, y])` gives `[x, y, $]`, as in Java, where Go dropped `$`. This can change LL prediction near the end of the start rule (`FullContextParsing/*` and parser tests that fall back to LL). Checked in D97's test.

### D96: only the EMPTY instance is the empty context
- Go: `runtime/Go/antlr/v4/prediction_context.go:121-123` `Equals`; `runtime/Go/antlr/v4/prediction_context_cache.go:26-28` `add`
- Java: `runtime/Java/src/org/antlr/v4/runtime/atn/EmptyPredictionContext.java` `equals`; `PredictionContextCache.java` `add`
- Ballerina: `runtime/Ballerina/prediction_context.bal` `PredictionContext.'equals`; `runtime/Ballerina/prediction_context_cache.bal` `PredictionContextCache.add`
- Kind: java-over-go
- Change: `'equals` on the empty context returns false once the identity test has failed (Go's statements kept in a comment), and `add` tests `ctx === BasePredictionContextEMPTY` instead of `ctx.isEmpty()`.
- Reason: K59 (decided 2026-12-03)
- Behaviour impact: none through the runtime's callers (K59); `BasePredictionContextEMPTY.'equals([$])` and `'equals(())` are false, as in Java. Checked in D97's test.

### D97: tests/prediction_context_test.bal
- Go: n/a
- Java: `runtime/Ballerina/experiments/ref/PcCheck.java` (local only) printed the expected values
- Ballerina: `runtime/Ballerina/tests/prediction_context_test.bal`
- Kind: added
- Change: Checks of hashes (the empty context, singletons, arrays with a nil parent), text (singletons, arrays, `[$]`, a singleton with no parent), equality (including the empty context against `[$]` and nil), `isEmpty`/`hasEmptyPath`, merges in both modes that don't reach `combineCommonParents` (singletons with the same or different return states and parents, `$` with a singleton and with an array, the one-element trim to a singleton), `predictionContextFromRuleContext`, and distinct ids, against Java's classes. Added with comparators.go (file 25): merges that build arrays of three entries (with `combineCommonParents` sharing equal parents, `$` merged into an array, parents merged under equal tops), a merge cache, `PredictionContextCache`, and `getCachedBasePredictionContext` (K60: the result equals Java's, but keeps the original object where Java rebuilds it on the cached parent).
- Reason: D90 and D94 to D96 depart from Go, and merges decide full-context prediction
- Behaviour impact: none (not part of the built package)

### D98: ATNConfig includes no object type
- Go: `runtime/Go/antlr/v4/atn_config.go:21-31` `ATNConfig` (implements `Collectable[*ATNConfig]`)
- Java: n/a
- Ballerina: `runtime/Ballerina/atn_config.bal` `ATNConfig`
- Kind: language
- Change: The class has no `*Collectable`; its `hash` and `'equals` make it a `Collectable` by its members. `ATNConfigSet` (file 26), which `ErrorListener`'s methods name, holds `ATNConfig` fields.
- Reason: E40 (section 3.5 rules), section 3.2 exception approved 2026-12-03; it holds only because the classes that include such object types are in files that sort after `dfa_state.bal` (E46, guarded by D125)
- Behaviour impact: none; a missing method would no longer be a compile error at the class, only where an `ATNConfig` is used as a `Collectable`

### D99: ATNConfig.String becomes toString
- Go: `runtime/Go/antlr/v4/atn_config.go:216` `(*ATNConfig).String`
- Java: n/a
- Ballerina: `runtime/Ballerina/atn_config.bal` `ATNConfig.toString`
- Kind: naming
- Change: Renamed per Q7. `fmt.Sprintf("(%v,%v%v%v%v)", ...)` becomes concatenation, with `sprint` for the state and the semantic context, which may be nil.
- Reason: Q7, E12, section 3.4
- Behaviour impact: none

### D100: lexer configurations compare as Java's do
- Go: `runtime/Go/antlr/v4/atn_config.go:304-326` `(*ATNConfig).LEquals`
- Java: `runtime/Java/src/org/antlr/v4/runtime/atn/LexerATNConfig.java` `equals(ATNConfig)`
- Ballerina: `runtime/Ballerina/atn_config.bal` `ATNConfig.lEquals`
- Kind: java-over-go
- Change: When both executors are nil the method goes on to `pEquals` instead of returning true (marked `// K11`; the `switch` becomes `if`/`else if`/`else`, with an empty first branch). A new test returns false when the other configuration's `cType` is not `lexerConfig` (`// K61`).
- Reason: K11, K61 (decided 2026-12-03)
- Behaviour impact: lexer configurations with no actions are equal only when their state, alt, contexts and suppression flag are too, as in Java; Go treated all of them as equal, which can merge distinct configurations in the lexer's configuration sets and DFA states. Checked in D102's test.

### D101: a nil lexer action executor hashes as 0
- Go: `runtime/Go/antlr/v4/atn_config.go:297` `a.lexerActionExecutor.Hash()`, with `runtime/Go/antlr/v4/lexer_action_executor.go:143-147` returning 61 for a nil receiver
- Java: `runtime/Java/src/org/antlr/v4/runtime/atn/LexerATNConfig.java` `hashCode` (`MurmurHash.update(hashCode, lexerActionExecutor)`, 0 for null)
- Ballerina: `runtime/Ballerina/atn_config.bal` `ATNConfig.lHash`
- Kind: java-over-go
- Change: Ballerina can't call a method on nil, so the nil test moves to the call site, and it uses Java's 0 instead of Go's 61.
- Reason: Q8 (Java's hash values)
- Behaviour impact: lexer configuration hashes equal Java's; hashes don't reach output. Checked in D102's test.

### D102: tests/atn_config_test.bal
- Go: n/a
- Java: `runtime/Ballerina/experiments/ref/AtnConfigCheck.java` (local only) printed the expected values
- Ballerina: `runtime/Ballerina/tests/atn_config_test.bal`
- Kind: added
- Change: Checks of parser and lexer configuration hashes (with a predicate as the semantic context, since Java hashes its empty one by identity, K56), text (with and without contexts, a predicate and `up=`), copies of the alt, depth and suppression flag, equality (state, alt, context, nil contexts, suppression, nil, lexer vs parser), the non-greedy flag through decision states, and the panic for a nil semantic context (K62), against Java's `ATNConfig` and `LexerATNConfig`. Java's lexer configurations get the predicate by reflection.
- Reason: D100 and D101 depart from Go
- Behaviour impact: none (not part of the built package)

### D103: comparators without generics
- Go: `runtime/Go/antlr/v4/comparators.go:22-150` `ObjEqComparator[T]`, `SemCComparator[T]`, `ATNConfigComparator[T]`, `ATNAltConfigComparator[T]`, `BaseATNConfigComparator[T]` and the instances
- Java: `ObjectEqualityComparator`, `ATNConfigSet.ConfigEqualityComparator`, `PredictionMode.AltAndContextConfigEqualityComparator` (no counterpart for `BaseATNConfigComparator`)
- Ballerina: `runtime/Ballerina/comparators.bal`
- Kind: language
- Change: Each comparator is one class that includes `Comparator`, whose methods take `any` (D60). `ObjEqComparator` casts its arguments to `Collectable`; the three configuration comparators cast them to `ATNConfig` locals `c1`, `c2` (or `c`) after Go's identity and nil tests, and Go's `o1`/`o2` become those locals in the rest of the body. The instances are module variables built with `new`, one `ObjEqComparator` per Go instantiation. `SemCComparator`, an empty generic struct that nothing uses, is an empty public class.
- Reason: Q4, D60
- Behaviour impact: none

### D104: configLookup hash with Java's 32-bit arithmetic
- Go: `runtime/Go/antlr/v4/comparators.go:78-85` `(*ATNConfigComparator).Hash1`
- Java: `runtime/Java/src/org/antlr/v4/runtime/atn/ATNConfigSet.java` `ConfigEqualityComparator.hashCode`
- Ballerina: `runtime/Ballerina/comparators.bal` `ATNConfigComparator.hash1`
- Kind: java-over-go
- Change: Each `31*hash + x` becomes `add32(mul32(31, hash), x)`.
- Reason: K27, Q8
- Behaviour impact: hashes equal Java's (e.g. 1457127643 for state 4, alt 1000000 and `{1:3}?`, where Go's 64-bit value differs); hashes don't reach output. Checked in D105's test.

### D105: tests/comparators_test.bal
- Go: n/a
- Java: `runtime/Ballerina/experiments/ref/CompCheck.java` (local only) printed the expected values
- Ballerina: `runtime/Ballerina/tests/comparators_test.bal`
- Kind: added
- Change: Checks of `ATNConfigComparator` (hash, including a large alt, and equality ignoring the context), `ATNAltConfigComparator` (hash, equality ignoring the alt) and `ObjEqComparator` against Java's `ConfigEqualityComparator`, `AltAndContextConfigEqualityComparator` (read by reflection) and `ObjectEqualityComparator`, plus `BaseATNConfigComparator` and K63's panic on nil. The test builds its own comparator instances (E45).
- Reason: D104 departs from Go
- Behaviour impact: none (not part of the built package)

### D106: ATNConfigSet includes no object type
- Go: `runtime/Go/antlr/v4/atn_config_set.go:14-56` `ATNConfigSet`
- Java: n/a
- Ballerina: `runtime/Ballerina/atn_config_set.bal` `ATNConfigSet`
- Kind: language
- Change: No `*Collectable`; `hash` and `'equals` make the class a `Collectable` by its members, since `ErrorListener`'s methods name it.
- Reason: E40, section 3.2 exception (approved 2026-12-03, D98; file order, E46, D125)
- Behaviour impact: none

### D107: ATNConfigSet.String becomes toString
- Go: `runtime/Go/antlr/v4/atn_config_set.go:259` `(*ATNConfigSet).String`
- Java: n/a
- Ballerina: `runtime/Ballerina/atn_config_set.bal` `ATNConfigSet.toString`
- Kind: naming
- Change: Renamed per Q7; Go's `s +=` loop pushes onto a `string[]` that is joined (section 3.4).
- Reason: Q7, E12
- Behaviour impact: none

### D108: configuration-set equality follows Java
- Go: `runtime/Go/antlr/v4/atn_config_set.go:25, 192-214` `configs`, `(*ATNConfigSet).Equals`
- Java: `runtime/Java/src/org/antlr/v4/runtime/atn/ATNConfigSet.java` `configs`, `equals`
- Ballerina: `runtime/Ballerina/atn_config_set.bal` `ATNConfigSet.configs`, `ATNConfigSet.'equals`
- Kind: java-over-go
- Change: `conflictingAlts` is compared with `===` instead of Go's switch, which compared the values when both were set (Go's switch is kept in a comment; `// K65`). `configs` is a non-optional `ATNConfig[]` starting as `[]`, and Go's `b.configs != nil` term is dropped (`// K66`).
- Reason: K65, K66 (decided 2026-12-03)
- Behaviour impact: two sets with equal but distinct conflicting-alt sets are unequal, as in Java, so the parser adds a new DFA state where Go reused an existing one; the DFA that `<DumpDFA()>` prints can differ (K65). Two empty sets are equal (unreachable, K66). Checked in D111's test.

### D109: configuration-set hash with Java's 32-bit arithmetic
- Go: `runtime/Go/antlr/v4/atn_config_set.go:228-234` `hashCodeConfigs`
- Java: `java.util.ArrayList.hashCode`, called by `ATNConfigSet.hashCode`
- Ballerina: `runtime/Ballerina/atn_config_set.bal` `ATNConfigSet.hashCodeConfigs`
- Kind: java-over-go
- Change: `31*h + config.Hash()` becomes `add32(mul32(31, h), config.hash())`.
- Reason: K27, Q8
- Behaviour impact: hashes equal Java's; Go's 64-bit sum would also overflow and panic in Ballerina (section 3.1). Checked in D111's test.

### D110: read-only messages
- Go: `runtime/Go/antlr/v4/atn_config_set.go:84, 155, 238, 252`
- Java: `runtime/Java/src/org/antlr/v4/runtime/atn/ATNConfigSet.java` `add`, `optimizeConfigs`, `clear`, `contains`
- Ballerina: `runtime/Ballerina/atn_config_set.bal` `add`, `optimizeConfigs`, `contains`, `clear`
- Kind: java-over-go
- Change: The panics carry Java's messages, `This set is readonly` and `This method is not implemented for readonly sets.`, with Go's tests unchanged (`// K67`).
- Reason: K67 (decided 2026-12-03)
- Behaviour impact: none through the runtime (K67). Checked in D111's test.

### D111: tests/atn_config_set_test.bal
- Go: n/a
- Java: `runtime/Ballerina/experiments/ref/ConfigSetCheck.java` (local only) printed the expected values
- Ballerina: `runtime/Ballerina/tests/atn_config_set_test.bal`
- Kind: added
- Change: Checks of adding and merging (contexts, depth, suppression, `dipsIntoOuterContext`), text with every flag, hash (also of a read-only set), `alts`, `getStates`, `getPredicates`, equality (equal and shared conflicting alts, `uniqueAlt`, empty sets, `fullCtx`, order), a full-context set keeping `$` (K58), `contains`, `clear`, the read-only messages and the lexer's ordered set, against Java's `ATNConfigSet` and `OrderedATNConfigSet`. `optimizeConfigs` itself is tested with atn_simulator.go (file 27, D117).
- Reason: D108 to D110 depart from Go
- Behaviour impact: none (not part of the built package)

### D112: DFAState includes no object type; its configs are never nil
- Go: `runtime/Go/antlr/v4/dfa_state.go:47-91, 97-101` `DFAState`, `NewDFAState`, `GetAltSet`
- Java: n/a
- Ballerina: `runtime/Ballerina/dfa_state.bal` `DFAState`
- Kind: language
- Change: No `*Collectable`, since `DFA`, which `IATNSimulator`'s methods name, holds `DFAState` fields; `hash` and `'equals` make it a `Collectable` by its members. `configs`, a pointer that `NewDFAState` always sets, is a non-optional `ATNConfigSet` initialised with `new` (as `JPCMap.store`, D60), so `GetAltSet`'s `d.configs != nil` test is dropped with a comment. `edges` stays `DFAState?[]?`, since Go tests it for nil; `setIthEdge` writes through a local, and an index past the end lengthens the array (E16) where Go panics, as in D88; Go's callers only write within the length they made.
- Reason: E40, section 3.2 exception (D98; file order, E46, D125); section 3.5 (nil)
- Behaviour impact: none

### D113: DFAState.String and PredPrediction.String become toString
- Go: `runtime/Go/antlr/v4/dfa_state.go:21, 134` `(*PredPrediction).String`, `(*DFAState).String`
- Java: n/a
- Ballerina: `runtime/Ballerina/dfa_state.bal` `PredPrediction.toString`, `DFAState.toString`
- Kind: naming
- Change: Renamed per Q7; `fmt.Sprintf("%d:%s%s", ...)` becomes concatenation, and `fmt.Sprint(p.pred)` becomes `sprint`, since the predicate may be nil.
- Reason: Q7, E12, section 3.4
- Behaviour impact: none

### D114: a DFA state's predicates print as Java's list
- Go: `runtime/Go/antlr/v4/dfa_state.go:137-138` `"=>" + fmt.Sprint(d.predicates)`
- Java: `runtime/Java/src/org/antlr/v4/runtime/dfa/DFAState.java` `toString` (`Arrays.toString(predicates)`)
- Ballerina: `runtime/Ballerina/dfa_state.bal` `DFAState.toString`
- Kind: java-over-go
- Change: The predictions are joined with `", "` inside brackets (`// K70`), where Go's `fmt.Sprint` separated them with a space.
- Reason: K70 (decided 2026-12-03)
- Behaviour impact: `=>[({1:2}?, 1), ({1:3}?, 2)]` where Go printed `=>[({1:2}?, 1) ({1:3}?, 2)]`; debug and trace output only. Checked in D117's test.

### D115: BaseATNSimulator field renames
- Go: `runtime/Go/antlr/v4/atn_simulator.go:17-18` fields `sharedContextCache`, `decisionToDFA`
- Java: n/a
- Ballerina: `runtime/Ballerina/atn_simulator.bal` `sharedContextCache_`, `decisionToDFA_`
- Kind: naming
- Change: Trailing underscore on both fields, which clash with the `sharedContextCache()` and `decisionToDFA()` methods (`IATNSimulator`).
- Reason: Q7, E7 (collisions)
- Behaviour impact: none (unexported)

### D116: getCachedContext locks the shared cache
- Go: `runtime/Go/antlr/v4/atn_simulator.go:21-29` `(*BaseATNSimulator).getCachedContext`
- Java: `runtime/Java/src/org/antlr/v4/runtime/atn/ATNSimulator.java` `getCachedContext` (`synchronized (sharedContextCache)`)
- Ballerina: `runtime/Ballerina/atn_simulator.bal` `BaseATNSimulator.getCachedContext`
- Kind: java-over-go
- Change: The `VisitRecord` and the call to `getCachedBasePredictionContext` are the cache's locked method `getCachedContextLocked` (`// K68`; D191, changed 2026-12-04 by the lock decision from a `lock` statement in this method). Go's `getCachedContext` also never releases its `VisitRecord` to the pool; that is kept.
- Reason: K68 (decided 2026-12-03), section 3.6, the lock decision (2026-12-04)
- Behaviour impact: none in the single-threaded test driver. Concurrent recognizers sharing a cache exclude each other there, as in Java, and also those sharing another cache (D191, E57). (Corrected 2026-12-04, E57: the old statement reached module variables through `getCachedBasePredictionContext`, so it was already one lock for every cache, not the simulator's lock as this entry said from E55.)

### D117: tests/dfa_state_test.bal
- Go: n/a
- Java: `runtime/Ballerina/experiments/ref/DfaStateCheck.java` (local only) printed the expected values
- Ballerina: `runtime/Ballerina/tests/dfa_state_test.bal`
- Kind: added
- Change: Checks of a DFA state's text (plain, accepting, with predicates and with none), hash, equality, `PredPrediction`'s text, the error state's number, `getCachedContext` without and with a cache, and `ATNConfigSet.optimizeConfigs` through a simulator (deferred from D111; K60: the first context keeps its own parent where Java rebuilds it on the cached one), against Java's `DFAState` and `ATNSimulator`; plus Go's `getAltSet` (K69), the default set's `fullCtx` (K71) and the edge helpers.
- Reason: D114 and D116 depart from Go
- Behaviour impact: none (not part of the built package)

### D118: lookahead pushes the follow state once
- Go: `runtime/Go/antlr/v4/ll1_analyzer.go:207-218` `(*LL1Analyzer).look3`
- Java: `runtime/Java/src/org/antlr/v4/runtime/atn/LL1Analyzer.java` `_LOOK` (the `RuleTransition` branch)
- Ballerina: `runtime/Ballerina/ll1_analyzer.bal` `LL1Analyzer.look3`
- Kind: java-over-go
- Change: `look3` descends with the context `look1` built; Go's second `SingletonBasePredictionContextCreate(ctx, t1.followState...)` is kept as a comment (`// K72`).
- Reason: K72 (decided 2026-12-03)
- Behaviour impact: none through the runtime. With no stop state, the only way the runtime calls the analyzer, Go's double push gives the same sets for every descriptor grammar (K72); it only repeats work. With a stop state after a rule call, the set is Java's where Go's was wrong, and on a nullable left-recursive ATN, which the tool rejects, the analysis ends where Go's recursed without end. Checked in D120's test (`look(st[2], st[3], ...)`).

### D119: LL1Analyzer's deferred calls and its state parameters
- Go: `runtime/Go/antlr/v4/ll1_analyzer.go:158-162, 212-214` (two `defer func() {...}()`); `look1`, `look2` parameters `s ATNState`
- Java: `LL1Analyzer.java` `_LOOK` (`try`/`finally`)
- Ballerina: `runtime/Ballerina/ll1_analyzer.bal` `LL1Analyzer.look1`, `look2`, `look3`, `getDecisionLookahead`
- Kind: language
- Change: Each deferred call runs explicitly where the function ends: the re-add of the rule index after the loop over the stack tops in `look1`, before its `return`, and the removal after the recursive `look1` call in `look3` (section 3.3); a panic in between would skip them, where Go's `defer` and Java's `finally` would still run. `look1` takes a non-optional `ATNState s`, and its callers cast the targets and return states they pass (Go would fail on a nil state at its first method call, except when `stopState` is also nil); `look2` keeps Go's unused first parameter as `_p1`. `getDecisionLookahead` holds `look[alt]` in a local, since the array element is `IntervalSet?`.
- Reason: section 3.3 (`defer`), section 3.5 (nil), section 2 (blank parameter)
- Behaviour impact: none

### D120: tests/ll1_analyzer_test.bal
- Go: n/a
- Java: `runtime/Ballerina/experiments/ref/Ll1Check.java` (local only) printed the expected values
- Ballerina: `runtime/Ballerina/tests/ll1_analyzer_test.bal`
- Kind: added
- Change: On a hand-built ATN of three rules (an optional token, a call to a nullable rule whose stop state leads back to the follow state, a recursive rule, a wildcard, a not-set and a predicate), checks of `look` without a context, with a stop state, with a context and with the root context, of `getDecisionLookahead` (including an alternative that reaches the predicate, one with no lookahead, and `()`), and of `ATN.nextTokens` and `getExpectedTokens` with the real analyzer (deferred from D89), against Java's `LL1Analyzer` and `ATN`. The stop state after a rule call, where Go's double push gives another set (K72), and the decision whose alternative reaches the predicate (state 17, the only check that reaches `LL1AnalyzerHitPred`) were added after the review of files 22 to 30; before that the test also passed with Go's double push.
- Reason: D118 departs from Go, and the analyzer gives the expected-token sets that error messages print
- Behaviour impact: none (not part of the built package)

### D121: DFA.String(literalNames, symbolicNames) becomes toString; typed results
- Go: `runtime/Go/antlr/v4/dfa.go:161, 118-159` `(*DFA).String`, `Len`, `Get`, `Put`, `sortedStates`
- Java: n/a
- Ballerina: `runtime/Ballerina/dfa.bal` `DFA.toString`, `len`, `get`, `put`, `sortedStates`
- Kind: naming
- Change: `String(literalNames, symbolicNames)` becomes `toString` with the same parameters (Q7, E30). `Get` and `Put` cast the `JStore`'s `any` results to `DFAState?`, and `sortedStates` copies the sorted `any[]` into a `DFAState[]` with a cast per element (D60).
- Reason: Q7, E30, Q4
- Behaviour impact: none

### D122: precedence start-state messages
- Go: `runtime/Go/antlr/v4/dfa.go:53, 68`
- Java: `runtime/Java/src/org/antlr/v4/runtime/dfa/DFA.java` `getPrecedenceStartState`, `setPrecedenceStartState`
- Ballerina: `runtime/Ballerina/dfa.bal` `getPrecedenceStartState`, `setPrecedenceStartState`
- Kind: java-over-go
- Change: Both panics carry Java's message, `Only precedence DFAs may contain a precedence start state.` (`// K74`).
- Reason: K74 (decided 2026-12-03)
- Behaviour impact: none through the runtime (K74). Checked in D124's test.

### D123: setPrecedenceStartState locks and grows the edges by copying
- Go: `runtime/Go/antlr/v4/dfa.go:78-86` `(*DFA).setPrecedenceStartState`
- Java: `runtime/Java/src/org/antlr/v4/runtime/dfa/DFA.java` `setPrecedenceStartState` (`synchronized (s0)`, `Arrays.copyOf`)
- Ballerina: `runtime/Ballerina/dfa.bal` `DFA.setPrecedenceStartState`; `runtime/Ballerina/dfa_state.bal` `DFAState.setPrecedenceEdgeLocked`
- Kind: java-over-go
- Change: The growth and the write are `s0`'s locked method `setPrecedenceEdgeLocked` (`// K75`; D190, changed 2026-12-04 by the lock decision from a `lock` statement in the `DFA` method, which locked the DFA). Go's `append(s0.getEdges(), make([]*DFAState, n)...)` becomes a copy of the edges (nil counts as empty) lengthened with `setLength` on the fresh copy, which fills with `()` (E26 does not apply to a fresh array), as Java's `Arrays.copyOf` does.
- Reason: K75 (decided 2026-12-03), section 3.5 (splices are recorded), section 3.6, the lock decision (2026-12-04)
- Behaviour impact: none in the single-threaded test driver; concurrent calls on one DFA are safe, as in Java, and they exclude every other locked edge method on `s0` (the simulators' `addDFAEdge`), as Java's `synchronized (s0)` and `synchronized (from)` do. Checked in D124's and D192's tests.

### D124: tests/dfa_test.bal
- Go: n/a
- Java: `runtime/Ballerina/experiments/ref/DfaCheck.java` (local only) printed the expected values
- Ballerina: `runtime/Ballerina/tests/dfa_test.bal`
- Kind: added
- Change: Checks of a precedence DFA's start state and its per-precedence start states (growing, negative precedence, missing entries), a plain DFA's panics (K74) and empty text, `len`, `get`, `put` and `sortedStates`, against Java's `DFA`, plus Go's `setPrecedenceDfa` (K73). The text of a DFA with states comes with `dfa_serializer.go` (file 31).
- Reason: D122 and D123 depart from Go
- Behaviour impact: none (not part of the built package)

### D125: tests/e40_probe_test.bal
- Go: n/a
- Java: n/a
- Ballerina: `runtime/Ballerina/tests/e40_probe_test.bal`
- Kind: added
- Change: Assigns a `PredictionContext`, an `ATNConfig`, an `ATNConfigSet` and a `DFAState` to `Collectable`, a rule start and a rule stop state to `ATNState`, and a terminal and an error node to `TerminalNode` and `ErrorNode`, and tests each with `is`. If a file added later breaks their subtyping through E40, the test file fails to compile with errors at these assignments, rather than somewhere unrelated (checked with file 32's `ErrorListener` shape in `a_error_listener.bal`).
- Reason: E40, E46 (the section 3.2 exception depends on file order); review of files 22 to 30
- Behaviour impact: none (not part of the built package)

### D126: the serializers' String becomes toString; LexerDFASerializer embeds by composition
- Go: `runtime/Go/antlr/v4/dfa_serializer.go:15-19, 37, 107-124` `DFASerializer`, `(*DFASerializer).String`, `LexerDFASerializer`, `(*LexerDFASerializer).getEdgeLabel`, `(*LexerDFASerializer).String`
- Java: n/a
- Ballerina: `runtime/Ballerina/dfa_serializer.bal` `DFASerializer.toString`, `LexerDFASerializer`
- Kind: naming
- Change: Both `String` methods become `toString` (Q7). `buf += ...` becomes pushes onto a `string[]` joined at the end, and `len(buf) == 0` tests the number of parts (non-empty parts, so the same test). `LexerDFASerializer`'s embedded `*DFASerializer` is a field `base`, initialised with `new` where Go's zero value is nil (as D46), and replaced by `newLexerDFASerializer`; `GetStateString` is delegated, and the fields are read through `base`. The `dfa` field is `DFA?`, and `toString` casts it, as Go's nil `dfa` would panic. `sb.Grow(6)` is dropped with a comment.
- Reason: Q7, E12, section 3.2 (Pattern 1), section 3.4 (builders)
- Behaviour impact: none

### D127: DFA dump edge labels follow Java's Vocabulary.getDisplayName
- Go: `runtime/Go/antlr/v4/dfa_serializer.go:71-81` `(*DFASerializer).getEdgeLabel`; `:21-35` `NewDFASerializer`
- Java: `runtime/Java/src/org/antlr/v4/runtime/dfa/DFASerializer.java` `getEdgeLabel` (`vocabulary.getDisplayName(i - 1)`), `runtime/Java/src/org/antlr/v4/runtime/VocabularyImpl.java` `getDisplayName`
- Ballerina: `runtime/Ballerina/dfa_serializer.bal` `DFASerializer.getEdgeLabel`, `newDFASerializer`
- Kind: java-over-go
- Change: An empty literal name (Go's generated stand-in for Java's null) falls through to the symbolic name, and an empty symbolic name to the number (`// K25`); Go returned the entry at the index, even `""`. `literalNames` and `symbolicNames` are non-optional `string[]`, since `NewDFASerializer` replaces nil with an empty list; Go's `!= nil` tests in `getEdgeLabel`, always true, are dropped with a comment, and the constructor's parameters are renamed `literalNames0`/`symbolicNames0` and defaulted with `(literalNames0 is ()) ? [] : literalNames0` (section 3.5, E44). For `i < 0`, Java's `getDisplayName` gives the number where Go and the port index the lists and panic; nothing calls it with `i < 0` (K83, closed with Go kept).
- Reason: K25 (decided 2026-11-30), section 3.5
- Behaviour impact: a `<DumpDFA()>` edge on a token with no literal name prints its symbolic name (or its number for token type 0), where Go printed an empty label (`s0--...`) for any such token whose type is below the last literal token's, since the generated `LiteralNames` has `""` there (the tool trims only trailing nulls). Checked in D130's test.

### D128: an accepting state's predicates print as Java's list in a DFA dump
- Go: `runtime/Go/antlr/v4/dfa_serializer.go:97-98` `"=>" + fmt.Sprint(s.predicates)`
- Java: `runtime/Java/src/org/antlr/v4/runtime/dfa/DFASerializer.java` `getStateString` (`Arrays.toString(s.predicates)`)
- Ballerina: `runtime/Ballerina/dfa_serializer.bal` `DFASerializer.getStateString`
- Kind: java-over-go
- Change: The predictions are joined with `", "` inside brackets (`// K76`), as D114 does for `DFAState.toString`; `fmt.Sprint(s.prediction)` is `prediction.toString()`.
- Reason: K76 (decided 2026-12-03)
- Behaviour impact: `:s2=>[({1:2}?, 1), ({1:3}?, 2)]` where Go printed `:s2=>[({1:2}?, 1) ({1:3}?, 2)]`, in `<DumpDFA()>` and `showDFA` output for a state resolved by predicates; no descriptor's expected output has one (K76). Checked in D130's test.

### D129: a lexer DFA edge label for an invalid code point
- Go: `runtime/Go/antlr/v4/dfa_serializer.go:115-122` `(*LexerDFASerializer).getEdgeLabel` (`sb.WriteRune(rune(i))`)
- Java: `runtime/Java/src/org/antlr/v4/runtime/dfa/LexerDFASerializer.java` `getEdgeLabel` (`appendCodePoint(i)`)
- Ballerina: `runtime/Ballerina/dfa_serializer.bal` `LexerDFASerializer.getEdgeLabel`
- Kind: language
- Change: The rune is written with `stringFromRune`, which gives U+FFFD for a surrogate, as Go does; Java would append a lone surrogate (section 3.4). For a value outside the code-point range, Java throws where Go and the port give U+FFFD (K83, closed with Go kept).
- Reason: section 3.4 (`string(r)`)
- Behaviour impact: none: lexer DFA edges are indexed 0 to 127 (`LexerATNSimulatorMaxDFAEdge`, Java's `MAX_DFA_EDGE`), so no surrogate reaches it.

### D130: tests/dfa_serializer_test.bal
- Go: n/a
- Java: `runtime/Ballerina/experiments/ref/DfaSerializerCheck.java` (local only) printed the expected values
- Ballerina: `runtime/Ballerina/tests/dfa_serializer_test.bal`
- Kind: added
- Change: A parser DFA dump with an accept state, a state resolved by predicates (K76), a state needing full context, a plain state, edges to the error state and to nil, and edge labels from literal names, symbolic names, neither (K25) and past both lists, with names and without; a lexer DFA dump (a newline, a NUL and a loop edge) and lexer edge labels above the edge range (a BMP and a supplementary character, and a surrogate, D129); a precedence DFA, whose start state is not printed; each through `DFA.toString`/`toLexerString` (deferred from D124) and through the serializer, against Java's `DFASerializer`, `LexerDFASerializer` and `DFA`. The empty cases (no start state, no states, only error edges, a precedence DFA with no states) give Go's `""` where Java's serializer gives null (K77, Go kept). The precedence DFA and the labels above 127 were added after the review of files 31 and 32 (R-31to32-4).
- Reason: D127 and D128 depart from Go
- Behaviour impact: none (not part of the built package)

### D131: the error listeners' embedded default listener and parameter types
- Go: `runtime/Go/antlr/v4/error_listener.go:17-99` `ErrorListener`, `DefaultErrorListener`, `ConsoleErrorListener`, `ProxyErrorListener` and their constructors
- Java: n/a
- Ballerina: `runtime/Ballerina/error_listener.bal`
- Kind: language
- Change: The embedded `*DefaultErrorListener` of `ConsoleErrorListener` and `ProxyErrorListener` is a field `base`, initialised with `new` where `new(T)` leaves Go's nil (as D46); the console listener delegates the three report methods to it, and the proxy, which overrides all four, keeps the field unused. Parameters that callers may pass as nil are optional (`RecognitionException? e`, as `NotifyErrorListeners` passes a nil error, and `BitSet? ambigAlts`/`conflictingAlts`, which Go's and Java's `DiagnosticErrorListener.getConflictingAlts` test for nil); the recognizer, DFA and configuration set are never nil and stay non-optional; `interface{}` is `any`; the default listener's blank parameters are `_p1` to `_p7`. The object type's methods name the classes `DFA`, `ATNConfigSet` and `BitSet`, which include no object type, as section 3.5 requires; the three classes that include `ErrorListener` stay in `error_listener.bal`, which sorts after `dfa_state.bal` (E46), and `tests/e40_probe_test.bal` (D125) passes. `Parser` is stubbed in `stubs.bal` as an empty object type until `parser.go` (file 43).
- Reason: section 3.2 (Pattern 1, and the E40 exception), section 3.5 (nil), section 2 (blank parameters), E40, E46
- Behaviour impact: none

### D132: a proxy listener without delegates panics with Java's message
- Go: `runtime/Go/antlr/v4/error_listener.go:69-72` `NewProxyErrorListener` (`panic("delegates is not provided")`)
- Java: `runtime/Java/src/org/antlr/v4/runtime/ProxyErrorListener.java` constructor (`NullPointerException("delegates")`)
- Ballerina: `runtime/Ballerina/error_listener.bal` `newProxyErrorListener`
- Kind: java-over-go
- Change: The parameter is `ErrorListener[]?`, since Go tests it for nil, and `()` panics with `delegates` (`// K82`).
- Reason: K82 (decided 2026-12-03)
- Behaviour impact: none through the runtime: the only caller, `getErrorListenerDispatch` (file 34), passes the recognizer's list, which is never nil. Checked in D133's test.

### D133: tests/error_listener_test.bal
- Go: n/a
- Java: `runtime/Ballerina/experiments/ref/ErrorListenerCheck.java` (local only) printed the expected values
- Ballerina: `runtime/Ballerina/tests/error_listener_test.bal`
- Kind: added
- Change: Checks that `ConsoleErrorListenerINSTANCE` prints `line 3:14 token recognition error at: '#'` on stderr (through a `test:Mock` of `io:fprintln`, which passes calls through to the real function outside that test: set in a `@test:BeforeSuite` function and restored by the test's `after` hook, even when it fails) and that its report methods print nothing; that a proxy forwards each of the four calls to every delegate in order (two recording listeners around a default one), including the lexer's call with no offending symbol and an exception, and accepts an empty list; that each listener is an `ErrorListener`; and the K82 panic; against Java's `ConsoleErrorListener`, `ProxyErrorListener` and `BaseErrorListener`. Java's `println` and `io:fprintln` end the line with the platform separator (`\r\n` on Windows; measured), Go's `Fprintln` with `\n`; the test infrastructure drops `\r` from a program's output (`StreamReader.java`). The pass-through, the lexer's call and the correction about `io:fprintln` came from the review of files 31 and 32 (R-31to32-1, R-31to32-2, R-31to32-4).
- Reason: D132 departs from Go, and the console text is what every error test prints
- Behaviour impact: none (not part of the built package)

### D134: the exceptions' embedded base exception, optional fields and `toString`
- Go: `runtime/Go/antlr/v4/errors.go:13-98` `RecognitionException`, `BaseRecognitionException`, `NewBaseRecognitionException`, and the embedded `*BaseRecognitionException` of the four exception structs (lines 100-227)
- Java: n/a
- Ballerina: `runtime/Ballerina/errors.bal`
- Kind: language
- Change: The embedded `*BaseRecognitionException` is a field `base`, initialised with `new` and replaced by the constructor's `newBaseRecognitionException(...)` (as D46), and each exception delegates `getMessage`, `getOffendingToken`, `getInputStream`, `getExpectedTokens` and `toString` (Go's zero-argument `String()`, Q7) to it; Go's writes to promoted fields (`i.offendingToken = ...`) go through `base`. Fields and parameters that hold Go pointers or interfaces are optional (`Recognizer?`, `Token?`, `RuleContext?`, `IntStream?`, `ATNConfigSet?`), with Go's zero values as defaults. `getExpectedTokens` and the constructor copy `recognizer` to a local before testing it (E22), and `getExpectedTokens` casts `getATN()`, which the `Recognizer` stub declares as `ATN?`, with `<ATN>`, which panics where Go would dereference nil. `newLexerNoViableAltException` takes `Lexer?`, since the lexer simulator may have no recognizer (`lexer_atn_simulator.go:318` tests it for nil). The `RecognitionException` stub is gone; `Lexer` is stubbed as an object type that includes `Recognizer`, and the `Recognizer` stub gained `getState` and `getATN`, until files 34 and 35.
- Reason: section 3.2 (Pattern 1), section 3.5 (nil, fields), section 2 (`String()`, Q7), E22
- Behaviour impact: none

### D135: the exception classes are distinct
- Go: `runtime/Go/antlr/v4/errors.go:100, 127, 178, 199, 237` `LexerNoViableAltException`, `NoViableAltException`, `InputMisMatchException`, `FailedPredicateException`, `ParseCancellationException`
- Java: n/a
- Ballerina: `runtime/Ballerina/errors.bal`
- Kind: language
- Change: The five classes are `distinct class`. Go tells them apart with a type switch (`error_strategy.go:105-114`), and classes are structural (E41): `InputMisMatchException` has only the `base` field and the delegations, so without `distinct` every other exception with a `base` field would pass `is InputMisMatchException`, and `FailedPredicateException`, tested after it in Go's switch, would be reported as a mismatched input. `BaseRecognitionException` and the object type `RecognitionException` stay plain; each class still belongs to `RecognitionException` (E41), and `tests/e40_probe_test.bal` now checks that for `BaseRecognitionException` and `LexerNoViableAltException`.
- Reason: section 3.5 (type-tested families), Q6, E41
- Behaviour impact: none (checked in D141's test)

### D136: `LexerNoViableAltException.toString` follows Java
- Go: `runtime/Go/antlr/v4/errors.go:119-125` `(*LexerNoViableAltException).String`
- Java: `runtime/Java/src/org/antlr/v4/runtime/LexerNoViableAltException.java` `toString`
- Ballerina: `runtime/Ballerina/errors.bal` `LexerNoViableAltException.toString`
- Kind: java-over-go
- Change: The symbol is escaped with `escapeWhitespace(symbol, false)` and the result is `LexerNoViableAltException('<symbol>')`, as Java's `String.format("%s('%s')", ...)`; Go returned `"LexerNoViableAltException" + symbol`, unescaped (`// K25`). Go's `l.input.Size()` and `l.input.(CharStream)` are `<IntStream>` and `<CharStream>` casts of the base's `input`.
- Reason: K25 (decided 2026-11-30)
- Behaviour impact: the text of a lexer exception, e.g. `LexerNoViableAltException('\t')` for a tab; no descriptor prints it. Checked in D141's test.

### D137: `NoViableAltException`'s offending token is the base exception's
- Go: `runtime/Go/antlr/v4/errors.go:127-176` `NoViableAltException`, `NewNoViableAltException`
- Java: `runtime/Java/src/org/antlr/v4/runtime/NoViableAltException.java` constructors (`setOffendingToken(offendingToken)`)
- Ballerina: `runtime/Ballerina/errors.bal` `NoViableAltException`, `newNoViableAltException`
- Kind: java-over-go
- Change: Go's struct declares its own `offendingToken` and `ctx` fields, which hide the base exception's, so `GetOffendingToken()` returned nil and the field `ctx` was never set; both fields are left out, and the constructor writes the offending token to `base` (`// K14`). The constructor replaces nil arguments as Go does (K86, Go kept), in the section 3.5 form `T x = x0 is () ? d : x0;` with the four parameters renamed `input0`, `startToken0`, `offendingToken0` and `ctx0` (section 2), and Go's statements in comments; `input` is cast with `<TokenStream>`, which panics on nil as Go's type assertion does.
- Reason: K14 (decided 2026-11-30), K86 (closed 2026-12-03), section 2 (assigned parameters), E44
- Behaviour impact: `getOffendingToken()` returns the offending token, as in Java, where Go's returned nil; `DefaultErrorStrategy` (file 47) reads the token through the base exception. Checked in D141's test.

### D138: Java's `InputMismatchException(Parser, int, ParserRuleContext)` added
- Go: n/a (`runtime/Go/antlr/v4/errors.go:182-193` has only `NewInputMisMatchException(recognizer)`)
- Java: `runtime/Java/src/org/antlr/v4/runtime/InputMismatchException.java` second constructor
- Ballerina: `runtime/Ballerina/errors.bal` `newInputMisMatchExceptionWithState`
- Kind: added
- Change: A second constructor that takes the ATN state and the context, sets the base's `offendingState` to the state (Java's `setOffendingState`) and the offending token to the current token. Java's `DefaultErrorStrategy.recoverInline` uses it for the context and state saved by `sync`, which Go lacks (K16); it is added here so that `error_strategy.bal` (file 47) can use it.
- Reason: K16 (decided 2026-11-30)
- Behaviour impact: none until file 47 (checked in D141's test)

### D139: `FailedPredicateException` reads the ATN through `IATNSimulator.ATN()`
- Go: `runtime/Go/antlr/v4/errors.go:214` `recognizer.GetInterpreter().atn.states[recognizer.GetState()]`
- Java: `runtime/Java/src/org/antlr/v4/runtime/FailedPredicateException.java` constructor (`recognizer.getInterpreter().atn.states.get(...)`)
- Ballerina: `runtime/Ballerina/errors.bal` `newFailedPredicateException`
- Kind: language
- Change: Go's `Parser.GetInterpreter()` returns the struct `*ParserATNSimulator`, and the constructor reads its `atn` field. The `Parser` stub's `getInterpreter()` returns the object type `IATNSimulator?` instead (section 3.5: an object type's method returns an object type, E40), so the constructor calls its `ATN()` method, which returns that field, and casts the result with `<IATNSimulator>` and `<ATN>`, which panic where Go would dereference nil. The state is cast with `<ATNState>` from `ATN.states` (`ATNState?[]`), and Go's `trans.(*PredicateTransition)` with `ok` is `if trans is PredicateTransition`, with Go's `trans2` as a local. A state whose first transition isn't a predicate gives rule and predicate index 0, as in Go (K87, Go kept).
- Reason: section 3.5 (E40; type assertions), K87 (closed 2026-12-03)
- Behaviour impact: none (checked in D141's test)

### D140: `ParseCancellationException.getMessage` returns Java's empty message
- Go: `runtime/Go/antlr/v4/errors.go:237-259` `ParseCancellationException` and its three methods (`panic("implement me")`)
- Java: `runtime/Java/src/org/antlr/v4/runtime/misc/ParseCancellationException.java`
- Ballerina: `runtime/Ballerina/errors.bal` `ParseCancellationException`
- Kind: java-over-go
- Change: `getMessage()` returns `""`, Java's null message (K85), where Go panicked (`// K3`); `getOffendingToken` and `getInputStream`, which Java's class doesn't have, keep Go's panic. Go's value-receiver methods are methods of the class, which is used through references as Go uses the struct through pointers (section 3.5). Java's cause and the `ParseCancellationError` sentinel (Q3a) are added with `error_strategy.go` (file 47), where `BailErrorStrategy` builds the exception (decided 2026-12-03).
- Reason: K3 (decided 2026-11-30), K85 (closed 2026-12-03)
- Behaviour impact: none: under Q3a the bail path no longer reports the exception, so nothing calls `getMessage` on it (checked in D141's test)

### D141: tests/errors_test.bal
- Go: n/a
- Java: `runtime/Ballerina/experiments/ref/ErrorsCheck.java` (local only) printed the expected values
- Ballerina: `runtime/Ballerina/tests/errors_test.bal`, and the test doubles in `tests/error_listener_test.bal`
- Kind: added
- Change: On a hand-built parser ATN (a state with cached next tokens {5, 7}, a predicate transition for rule 2 and predicate 3, and a precedence predicate transition), checks against Java's exceptions: the base exception's message, offending state from the recognizer (-1 without one), expected tokens (`()` without a recognizer) and `toString` (K84, Go kept); `LexerNoViableAltException`'s text for an index on a letter, a tab, a non-BMP character, the end and -1 (D136), its state, empty message (K85), input, start index and configurations; `NoViableAltException` with all arguments nil (Go.stg's call) and with all given, including the offending token (D137); both `InputMisMatchException` constructors (D138); `FailedPredicateException`'s message with and without a fail message, rule and predicate index, at a precedence predicate (0 and 0), offending token, context and state (D139); `ParseCancellationException` (D140); and that each exception is a `RecognitionException` and only an instance of its own class (D135). The doubles in `tests/error_listener_test.bal` were extended: `TestRecognizer` (also a `Lexer`) and `TestParser` implement the new stub methods, with settable state, ATN, interpreter, context, input and current token, and `TestException` implements `RecognitionException`'s three methods. A `TestTokenStream` double is in the new file.
- Reason: D135 to D140 depart from Go or from Java's shape
- Behaviour impact: none (not part of the built package)

### D142: the recognizer's object type, optional name lists and quoted `listener`
- Go: `runtime/Go/antlr/v4/recognizer.go:14-50` `Recognizer`, `BaseRecognizer`, `NewBaseRecognizer`, and the methods
- Java: n/a
- Ballerina: `runtime/Ballerina/recognizer.bal`
- Kind: language
- Change: `BaseRecognizer` includes no object type: like Go's struct, it lacks `GetATN`, so it is not a `Recognizer`; the lexer and parser that embed it are. The name lists are `string[]?` with `()` as Go's nil, since `parser_atn_simulator.go:1471` tests `GetLiteralNames() != nil` and `trees.go` tests rule names for nil; `getError` returns, and `setError` takes, `RecognitionException?` (Go.stg passes nil to `SetError`). The object type's unnamed parameters take Java's names (`_localctx`, `ruleIndex`, `actionIndex`, `localctx`, `precedence`), and Go's blank ones are `_p1` to `_p3`. `listener` is a keyword and is quoted (`'listener`, E7). `getATN` returns `ATN?` (Go's `*ATN`), so `errors.bal`'s `<ATN>` cast stays. `GetErrorHeader` casts the offending token with `<Token>`, which panics where Go would dereference nil. `fmt.Println` is `io:println`, and the unused caches `tokenTypeMapCache` and `ruleIndexMapCache` are `map<int>`. The `Recognizer` stub is gone.
- Reason: section 3.5 (nil, interface parameters), section 2 (unnamed and blank parameters, keywords), E7
- Behaviour impact: none

### D143: tests/recognizer_test.bal
- Go: n/a
- Java: `runtime/Java/src/org/antlr/v4/runtime/Recognizer.java` (expected values read from the code)
- Ballerina: `runtime/Ballerina/tests/recognizer_test.bal`, and the test doubles in `tests/error_listener_test.bal`
- Kind: added
- Change: Checks the new recognizer's state (-1), single console listener and nil name lists; the name getters (with K89's token names), state and error setters; that added listeners receive a dispatched call in order and that `removeErrorListeners` empties the list; `getTokenErrorDisplay` for no token, escaped whitespace, and empty text (K91); `getErrorHeader`; and Go's panics (K88, K90). `TestRecognizer` and `TestParser` now delegate the `Recognizer` methods to a `BaseRecognizer` (created in `init`, since a field default can't call a non-isolated function, E43), and `tests/errors_test.bal` sets their state with `setState`.
- Reason: the Recognizer stub is replaced
- Behaviour impact: none (not part of the built package)

### D144: the lexer's embedded recognizer, optional fields and `virt`
- Go: `runtime/Go/antlr/v4/lexer.go:18-120` `Lexer`, `BaseLexer`, `NewBaseLexer`, the constants, and the methods
- Java: n/a
- Ballerina: `runtime/Ballerina/lexer.bal`
- Kind: language
- Change: The embedded `*BaseRecognizer` is a field `base`, set by `newBaseLexer` to `newBaseRecognizer()` (as D46), with a one-line delegation for each of its promoted methods; Go's promoted field `GrammarFileName` is `base.grammarFileName`. `BaseLexer` includes `*Lexer`, which includes `*TokenSource` and `*Recognizer` (no shared members). Fields that hold Go interfaces or pointers are optional with `()` as Go's nil: `interpreter` (`ILexerATNSimulator?`), `virt` (`Lexer?`, set to the lexer itself by `newBaseLexer`, as Go's `lexer.Virt = lexer`), `input`, `factory`, `token` and `tokenFactorySourcePair`; Go's calls through them are casts (`<CharStream>self.input`, `<ILexerATNSimulator>self.interpreter`, `<Lexer>self.virt`, `<TokenFactory>self.factory`), which panic where Go would dereference nil; `reset` copies `input` to a local before its nil test (E22), and `nextToken` and `getTokenFactory` return their fields with a cast (Go returned a possibly nil interface). `getInterpreter` returns `ILexerATNSimulator?` and `setInputStream` takes `CharStream?`, since Go's `SetInputStream` and `Reset` handle a nil input. Go's struct literals `&TokenSourceCharStreamPair{lexer, input}` are `new` plus two assignments (section 3.5). `PopMode` ignores `intStackPop`'s error as Go's `i, _ :=` does, with Go's zero value 0. `fmt.Println` is `io:println`, and `fmt.Sprint` of the mode stack is `sprintSlice`. `listener` and `start` are keywords and are quoted (E7). `ILexerATNSimulator` is stubbed in `stubs.bal` with its six methods until `lexer_atn_simulator.go` (file 40); the `Lexer` stub is gone.
- Reason: section 3.2 (Pattern 1), section 3.5 (nil, fields, struct literals), section 2 (keywords), E22, E7
- Behaviour impact: none

### D145: `safeMatch` tests the returned exception (Q3b)
- Go: `runtime/Go/antlr/v4/lexer.go:166-178` `(*BaseLexer).safeMatch`
- Java: `runtime/Java/src/org/antlr/v4/runtime/Lexer.java` `nextToken` (`catch (LexerNoViableAltException e)`)
- Ballerina: `runtime/Ballerina/lexer.bal` `BaseLexer.safeMatch`, and `ILexerATNSimulator.'match` in `stubs.bal`
- Kind: language
- Change: `'match` returns `int|RecognitionException` (Q3b, option (c)), and `safeMatch`, which keeps `returns int`, tests `r is RecognitionException` where Go's deferred `recover()` tested `e.(RecognitionException)`: it calls `notifyListeners` and `recover` and returns `LexerSkip`. No panic is caught, so a runtime panic, or one from an action or predicate, propagates, as in Java, where Go's `recover()` swallowed any panic that wasn't a `RecognitionException` (K23). Go's named result `ret` is the returned value.
- Reason: Q3b (decided 2026-12-03), K23 (decided 2026-11-30)
- Behaviour impact: a panic other than a recognition error is no longer swallowed (Java's behaviour); none for the lexer error tests, which see the same report and recovery (checked in D148's test)

### D146: `NextToken`'s deferred release runs before each return
- Go: `runtime/Go/antlr/v4/lexer.go:186-193` `(*BaseLexer).NextToken` (`defer func() { b.input.Release(tokenStartMarker) }()`)
- Java: `runtime/Java/src/org/antlr/v4/runtime/Lexer.java` `nextToken` (`finally { _input.release(tokenStartMarker); }`)
- Ballerina: `runtime/Ballerina/lexer.bal` `BaseLexer.nextToken`
- Kind: language
- Change: The deferred closure becomes `(<CharStream>self.input).release(tokenStartMarker);` before each of the two `return`s; like Go's closure, it reads the `input` field at exit time. Go's comments are kept where the `defer` was. A panic inside the loop (from an action, a predicate, or a cast of a nil field) skips the release, where Go's `defer` and Java's `finally` would still run it.
- Reason: section 3.3 (`defer`)
- Behaviour impact: none for the runtime's streams, whose `release` does nothing (`InputStream`); a lexer that panics is not recovered from in either runtime

### D147: K23's lexer items: null text, the source name and the escaped error text
- Go: `runtime/Go/antlr/v4/lexer.go:103, 133, 150-152, 205, 321, 349-351, 382-389` (`text`, `GetSourceName`, `EmitEOF`, `GetText`, `notifyListeners`)
- Java: `runtime/Java/src/org/antlr/v4/runtime/Lexer.java` `_text`, `getSourceName`, `emitEOF`, `getText`, `notifyListeners`, `getErrorDisplay(String)`
- Ballerina: `runtime/Ballerina/lexer.bal`
- Kind: java-over-go
- Change: `text` is `string?`, with `()` for Java's null where Go set `""` (the constructor, `reset`, `nextToken`), `emitEOF` passes `()` to the factory where Go passed `""`, and `getText` tests `text !is ()` (copied to a local, E22) where Go tested `!= ""`; so an empty override from an action gives an empty token text, as in Java, and the factory (D34) reads the input's text only when no override was set. `getSourceName` returns the input's source name where Go returned the grammar file name. `notifyListeners` escapes the offending text with Java's `getErrorDisplay(String)`, added as a non-public method that pushes `getErrorDisplayForChar` of each code point (`\n`, `\t`, `\r` become `\\n`, `\\t`, `\\r`); Java loops over UTF-16 chars, which gives the same text (K29). Each place is marked `// K23`.
- Reason: K23 (decided 2026-11-30), K29 (closed 2026-12-03)
- Behaviour impact: a lexer error at a tab, newline or carriage return prints `token recognition error at: '\t'` with the escape, as Java does, where Go printed the raw character; an empty `setText("")` gives an empty token text, as in Java. No descriptor sees either: none of the 20 expected `token recognition error` lines has a tab, newline or carriage return in its text (the only whitespace is a space, which isn't escaped), and no descriptor or test template calls `setText` (corrected after review R-34to37-3). Checked in D148's test.

### D148: tests/lexer_test.bal
- Go: n/a
- Java: `runtime/Java/src/org/antlr/v4/runtime/Lexer.java` (expected values read from the code)
- Ballerina: `runtime/Ballerina/tests/lexer_test.bal`; `tests/errors_test.bal` and `tests/error_listener_test.bal` changed
- Kind: added
- Change: Drives `BaseLexer` with a simulator double (`FakeLexerSim`, one character per match; a space skips, `+` asks for more, `e` sets an empty text, `#` and a tab return a `LexerNoViableAltException`) and checks: the tokens' text, positions and types, the skipped space, `more`, the error report (escaped text, line and column, through a recording listener) and the recovery through the simulator (D145, D147), the EOF token (twice), `reset` and `getAllTokens`; the empty and non-empty text overrides and `getText`; the mode passed to the simulator, `pushMode`/`popMode`, the empty-stack panic (K93) and `reset` of the modes; `getErrorDisplay`, `getCharErrorDisplay`, `getSourceName` (K23), `recover` with each kind of exception and at EOF (K94), `setInputStream`, and the panic without input (K92). Added after review R-34to37-5, with values from `experiments/ref/LexerEdgeCheck.java` (local only): an error at EOF inside a `more` sequence (the double fails at EOF when `failAtEOF` is set), `more` followed by `skip`, `getAllTokens` when the first token is an error, and `emitEOF` right after `setInputStream`. `tests/errors_test.bal` builds its lexer exceptions with a real `BaseLexer`, and `TestRecognizer` is now only a `Recognizer`.
- Reason: the Lexer stub is replaced, and D145 to D147 depart from Go
- Behaviour impact: none (not part of the built package)

### D149: the lexer actions' embedded base action and distinct classes
- Go: `runtime/Go/antlr/v4/lexer_action.go` `LexerAction`, `BaseLexerAction` and the eight action structs, their constructors and the three `INSTANCE` variables
- Java: n/a
- Ballerina: `runtime/Ballerina/lexer_action.bal`
- Kind: language
- Change: Each action's embedded `*BaseLexerAction` is a field `base`, set by its constructor to `newBaseLexerAction(...)` (as D46), with delegations for the promoted methods it doesn't override; Go's reads and writes of promoted fields (`l.actionType`, `l.isPositionDependent = true`) go through `base`. `BaseLexerAction` and the eight actions include `*LexerAction`; the object type keeps Go's unexported `getActionType`, `getIsPositionDependent` and `execute` as non-public methods. The eight action classes are `distinct`: Go's `Equals` methods test `other.(*LexerTypeAction)` and the like, and `LexerPushModeAction` and `LexerModeAction` have the same members, so a plain class would pass the other's `is` test (E41). `l == other` is `self === other`; Go's zero-argument `String()` is `toString()` (Q7); `LexerPopModeAction.execute` discards `popMode`'s result. `LexerIndexedCustomAction.lexerAction` is `LexerAction?` and is cast where Go calls it. The empty `LexerAction` stub is gone.
- Reason: section 3.2 (Pattern 1), section 3.5 (type-tested families, nil), Q6, Q7, E41
- Behaviour impact: none

### D150: K12, K13 and K25 in the lexer actions
- Go: `runtime/Go/antlr/v4/lexer_action.go:146-148` `(*LexerTypeAction).String`, `:401-427` `LexerIndexedCustomAction` and its constructor, `:443-452` `(*LexerIndexedCustomAction).equals`
- Java: `runtime/Java/src/org/antlr/v4/runtime/atn/LexerTypeAction.java` `toString`, `LexerIndexedCustomAction.java` `isPositionDependent`, `equals`
- Ballerina: `runtime/Ballerina/lexer_action.bal`
- Kind: java-over-go
- Change: `LexerTypeAction.toString` returns `type(N)` where Go returned `actionType(N)` (K25). `LexerIndexedCustomAction` leaves out Go's own `isPositionDependent` field, which hid the base's, and the constructor sets the base's field, so `getIsPositionDependent` returns true, as Java's `isPositionDependent()` (K13). Its comparison, lower-case `equals` in Go and so never called through `LexerAction.Equals` (which reached the base's action-type comparison), is the class's `'equals` (K12). Each is marked in the code.
- Reason: K12, K13, K25 (decided 2026-11-30)
- Behaviour impact: the indexed action now compares offset and wrapped action, and reports position dependence, as in Java; this matters for lexer DFA state equality (`LexerActionExecutor`, file 37) in grammars with actions in the middle of a rule. The type action's text appears only in debug output. Checked in D151's test.

### D151: tests/lexer_action_test.bal
- Go: n/a
- Java: `runtime/Ballerina/experiments/ref/LexerActionCheck.java` (local only) printed the expected values
- Ballerina: `runtime/Ballerina/tests/lexer_action_test.bal`
- Kind: added
- Change: For each of the nine actions, checks the action type, position dependence (K13), hash and string (K25) against Java's; `'equals` for equal and unequal fields, across classes with the same members (D149), for the singletons, and for indexed actions (K12); and that each action's `execute` changes the lexer as its Java counterpart does (on a `BaseLexer` with `tests/lexer_test.bal`'s simulator double), with the custom action reaching the base lexer's `action` panic (K88) and the base action's `Not implemented`.
- Reason: D149 and D150 depart from Go
- Behaviour impact: none (not part of the built package)

### D152: the lexer action executor's shape
- Go: `runtime/Go/antlr/v4/lexer_action_executor.go` `LexerActionExecutor`, `NewLexerActionExecutor`, `LexerActionExecutorappend`, `fixOffsetBeforeMatch`, `Hash`, `Equals`
- Java: n/a
- Ballerina: `runtime/Ballerina/lexer_action_executor.bal`
- Kind: language
- Change: The class includes no object type: it is the type of fields of `ATNConfig` and `DFAState`, which lie on E40's path through `ATNConfigSet` (section 3.2, exception; as `ATNConfig` in D98 and `DFAState` in D112). Its `hash` and `'equals(any)` make it a `Collectable` by its members alone, and `tests/e40_probe_test.bal` (D125) now checks that, statically and at run time. Go's `Equals(other interface{})` takes `any`; its `othert == nil` test is a comment, since `()` already fails the `is LexerActionExecutor` test. Go's nil-receiver branch of `Hash` (61) can't be a method and is kept as a comment; callers test for nil (D101). `slices.EqualFunc` (`golang.org/x/exp/slices`) is a loop over the two lists (Q17). In `fixOffsetBeforeMatch`, Go's nil slice is `LexerAction[]?`, its `make` plus `append` copy is a fresh array filled with `push`, and the write goes through a cast local (section 3.5). `NewLexerActionExecutor`'s assigned parameter is renamed `lexerActions0` (section 2) and the nil default is `(lexerActions0 is ()) ? [] : lexerActions0`, parenthesized because `() ? []` parses as the array type `()?[]`. The exported `LexerActionExecutorappend` is `lexerActionExecutorappend` (section 2). The `LexerActionExecutor` stub is gone.
- Reason: section 3.2 (E40 exception), section 3.5, section 2, Q17, E40, E46
- Behaviour impact: none

### D153: `append` copies the actions (K4)
- Go: `runtime/Go/antlr/v4/lexer_action_executor.go:46-52` `LexerActionExecutorappend`
- Java: `runtime/Java/src/org/antlr/v4/runtime/atn/LexerActionExecutor.java` `append` (`Arrays.copyOf`)
- Ballerina: `runtime/Ballerina/lexer_action_executor.bal` `lexerActionExecutorappend`
- Kind: java-over-go
- Change: The new executor's list is `slice(0)` of the old one plus the new action (`// K4`). Go's `append` can write into the old executor's backing array when it has spare capacity, and Ballerina's `push` on the shared array would always change the old executor.
- Reason: K4 (decided 2026-11-30)
- Behaviour impact: none against Java; a verbatim port would have changed executors already stored in lexer DFA states. Checked in D155's test.

### D154: `execute`'s deferred seek runs after the loop
- Go: `runtime/Go/antlr/v4/lexer_action_executor.go:118-141` `(*LexerActionExecutor).execute` (`defer func() { if requiresSeek { input.Seek(stopIndex) } }()`)
- Java: `runtime/Java/src/org/antlr/v4/runtime/atn/LexerActionExecutor.java` `execute` (`finally`)
- Ballerina: `runtime/Ballerina/lexer_action_executor.bal` `LexerActionExecutor.execute`
- Kind: language
- Change: The deferred closure becomes the `if requiresSeek { input.seek(stopIndex); }` after the loop, reading `requiresSeek` at exit time as the closure did. A panic from an action (a custom action's user code) skips it, where Go's `defer` and Java's `finally` would still seek.
- Reason: section 3.3 (`defer`)
- Behaviour impact: none: nothing recovers a lexer after an action panics

### D155: tests/lexer_action_executor_test.bal
- Go: n/a
- Java: `runtime/Ballerina/experiments/ref/LexerActionExecutorCheck.java` (local only) printed the expected values
- Ballerina: `runtime/Ballerina/tests/lexer_action_executor_test.bal`; `tests/e40_probe_test.bal` changed
- Kind: added
- Change: Checks against Java the executors' hashes (including an empty one, and K97's nil), `append` with and without an executor and that it leaves the old executor unchanged (D153), `fixOffsetBeforeMatch` (a new executor whose custom action is indexed, and the same executor when nothing needs an offset), and `'equals`; and, with a recording action on `tests/lexer_test.bal`'s lexer double, the input positions at which `execute` runs indexed, position-dependent and other actions and the final seek (D154). Added after review R-34to37-5, with values from `experiments/ref/LexerEdgeCheck.java`: two indexed actions, the second landing on the stop index or not, and `fixOffsetBeforeMatch` on a partly indexed executor. The E40 probe gained `LexerActionExecutor` as a `Collectable` (D152).
- Reason: D152 to D154 depart from Go
- Behaviour impact: none (not part of the built package)

### D156: the deserializer's shape
- Go: `runtime/Go/antlr/v4/atn_deserializer.go` (whole file)
- Java: n/a
- Ballerina: `runtime/Ballerina/atn_deserializer.bal`
- Kind: language
- Change: Go's `data []int32` is `int[]` (section 3.1). The pair structs `loopEndStateIntPair` and `blockStartStateIntPair` are module-private classes built with `new` and assigned field by field (section 3.5; `loopEndStateIntPair.item0` is typed as in D157). `NewATNDeserializer`'s nil default is `options0 is () ? defaultATNDeserializationOptions_ : options0` (E44, Q7's renamed variable), and the stored `options` is `ATNDeserializationOptions?`, cast where Go dereferences it. Go's preallocations (`make([]T, 0, n)`, `readSets`'s capacity check) are empty arrays grown with `push`, the capacity check kept as a comment; `make([]int, n)` and `make([]*RuleStartState, n)` are `setLength` on fresh arrays (section 3.5), the state lists typed `ATNState?[]` as in `ATN` (D82). `readSets`'s unnamed first parameter is `_p1` and its assigned `sets` is `sets0`; `edgeFactory`'s blank third parameter is `_p3`. Go's type assertions are casts, its `x, ok := y.(T)` tests and type switches are `is` chains (in `verifyATN`, an `if`/`else if` chain in Go's case order, with Go's `default` last), and its `switch` on constants is `match`. In `stateFactory`, Go's `var s ATNState` is `ATNState? s = ()`, cast at `SetRuleIndex`, because Ballerina doesn't count the `_` arm's panic as assigning `s`. Fields Go reaches through embedded structs (`bypassStart.BaseBlockStartState.BaseDecisionState.BaseATNState.ruleIndex`) are reached through the `base` chain (Pattern 1), and `&bypassStart.BaseDecisionState` is `bypassStart.base.base`.
- Reason: sections 2, 3.1, 3.5 and 3.7, E44, Q7, D82
- Behaviour impact: none

### D157: `loopEndStateIntPair.item0` is an `ATNState?`
- Go: `runtime/Go/antlr/v4/atn_deserializer.go:14-17` `loopEndStateIntPair.item0 *LoopEndState`
- Java: n/a (Java uses `Pair<LoopEndState,Integer>`)
- Ballerina: `runtime/Ballerina/atn_deserializer.bal` `loopEndStateIntPair`
- Kind: language
- Change: The field is typed with the object type `ATNState?` instead of the class `LoopEndState?`, and `readStates` casts it back to `LoopEndState` where it sets `loopBackState` (Go's code already reads it as a `*LoopEndState` there).
- Reason: E50 and the section 3.5 row added with it: with the class as the field type, `atn_deserializer.bal` (which sorts before `atn_simulator.bal`) made `DFAState` and `BaseATNSimulator` lose their object types
- Behaviour impact: none

### D158: tests/atn_deserializer_test.bal and more E40 probe checks
- Go: n/a
- Java: `runtime/Ballerina/experiments/ref/AtnDeserializerCheck.java` (local only) printed the expected values, from the ATNs of `experiments/ref/atn/DLexer.g4` and `DParser.g4` serialized by the tool's Java target
- Ballerina: `runtime/Ballerina/tests/atn_deserializer_test.bal`; `tests/e40_probe_test.bal` changed
- Kind: added
- Change: Deserializes a lexer ATN (two modes, a channel, every lexer action type, a predicate, a non-greedy loop, sets, a not-set, a code point above U+FFFF) and a parser ATN (left recursion with precedence predicates, `*`, `+` and `?` blocks, a predicate, an action, a not-set, a wildcard, `EOF`) and compares a dump of every state (type, rule, epsilon-only, decision, greediness, end, start and loop-back states, precedence flags) and transition (type, target and arguments, label), the decisions, rules, modes and lexer actions with Java's; checks that the bypass option leaves a lexer ATN unchanged, Go's panics for a wrong version and an invalid state type (K99) and for the bypass option on a parser ATN (K101, D159), and `stringInSlice`. The E40 probe (D125) gained a second test, `e40FamiliesKeepTheirObjectTypes`, after review E40-file38: `BaseATNSimulator` as an `IATNSimulator` (which broke in this file's first draft and only `tests/errors_test.bal` caught), and one class from each family that includes an object type (block, decision and other states, `BaseLexer`, lexer actions, error listeners, a parser rule context, a token, a char stream, the token factory, a transition, a predicate), statically and at run time.
- Reason: the file is new, and E50 showed a gap in the probe
- Behaviour impact: none (not part of the built package)

### D159: a bound test where Go's write would panic (K101)
- Go: `runtime/Go/antlr/v4/atn_deserializer.go:333` `atn.ruleToTokenType[i] = atn.maxTokenType + i + 1`
- Java: `runtime/Java/src/org/antlr/v4/runtime/atn/ATNDeserializer.java` `generateRuleBypassTransitions` (allocates `ruleToTokenType` first)
- Ballerina: `runtime/Ballerina/atn_deserializer.bal` `generateRuleBypassTransitions`
- Kind: language
- Change: Before the write, `if i >= atn.ruleToTokenType.length() { panic error("index out of range [<i>] with length <n>"); }`, Go's runtime message. A parser ATN's `ruleToTokenType` is nil in Go and empty here; Go's write panics, while writing past the end of a Ballerina `int[]` grows it (E5b), which would carry the port into Go's endless `for count > 0` loop in `generateRuleBypassTransition` (K101).
- Reason: K101 (Go kept), E5b
- Behaviour impact: none: the panic is Go's, and nothing sets the bypass option (K101)

### D160: the common token stream's shape
- Go: `runtime/Go/antlr/v4/common_token_stream.go` (whole file)
- Java: n/a
- Ballerina: `runtime/Ballerina/common_token_stream.bal`
- Kind: naming
- Change: The `index` field is `index_`, because it clashes with the `index()` method (Q7, E7). `NewCommonTokenStream`'s struct literal is `new` plus one assignment per field (section 3.5). Nil results are optional types: `LT`/`LB` return `Token?`, and `GetTokens`, `GetHiddenTokensToRight`/`ToLeft` and `filterForChannel` return `Token[]?`; the nil interface `tokenSource` is `TokenSource?`, cast where Go calls it. The assigned parameters are `stop0` (`GetTokens`) and `i0` (`NextTokenOnChannel`, `previousTokenOnChannel`); `Release`'s blank parameter is `_p1`; the locals `from` and the parameter `start` are quoted (`'from`, `'start`). The results of `Sync` that Go discards are assigned to `_`. `GetTextFromInterval`'s `s += t.GetText()` collects parts and joins them (section 3.4). The class includes `*TokenStream`.
- Reason: Q7, E7, sections 2, 3.4 and 3.5
- Behaviour impact: none

### D161: K21's token-stream items follow Java
- Go: `runtime/Go/antlr/v4/common_token_stream.go:69-73, 162, 207-227, 232-238` (`Reset`, `GetTokens`, `NextTokenOnChannel`, `previousTokenOnChannel`)
- Java: `runtime/Java/src/org/antlr/v4/runtime/BufferedTokenStream.java` `reset`, `get(int, int)`, `nextTokenOnChannel`, `previousTokenOnChannel`
- Ballerina: `runtime/Ballerina/common_token_stream.bal`
- Kind: java-over-go
- Change: `reset` only seeks to 0, keeping the buffered tokens (Go also cleared `tokens` and `fetchedEOF`, kept as a comment); `getTokens` includes `stop` (Go's loop stopped before it); `nextTokenOnChannel` uses its `channel` parameter (Go's was blank and used `c.channel`), so the parameter is named `channel` as in Java; `previousTokenOnChannel` syncs, returns the last index when `i` is past the buffer, and stops at EOF, as Java's does (Go's loop is kept as a comment). Each place is marked `// K21`.
- Reason: K21 (decided 2026-11-30: follow Java)
- Behaviour impact: `reset` keeps the tokens; `getTokens` returns one more token; `getHiddenTokensToRight(i, ch)` with `ch` other than the stream's channel and `LT(-k)` across a hidden EOF follow Java. The test driver uses channel 0, so `nextTokenOnChannel`'s two callers pass the stream's own channel; no descriptor calls `getTokens` or `reset` on a token stream. Checked in D162

### D162: tests/common_token_stream_test.bal
- Go: n/a
- Java: `runtime/Ballerina/experiments/ref/CommonTokenStreamCheck.java` (local only) printed the expected values
- Ballerina: `runtime/Ballerina/tests/common_token_stream_test.bal`; `tests/lexer_test.bal` changed
- Kind: added
- Change: Over `tests/lexer_test.bal`'s lexer double, which now sends `h` to channel 1: `LT` and `LA` forward and backward, `consume` (and the panic at EOF), `seek`, `index`, `size`, the hidden tokens to the right and left (with `-1`, the hidden channel and the default channel, and the range panic), `getTokens` with and without a type set (K21), the text of the whole stream, an interval, two tokens and a negative interval, `reset` keeping the tokens (K21), `getNumberOfOnChannelTokens`, the tokens' text with their channels, a stream whose first tokens are hidden, and a stream on channel 1. It asserts Go's results where K102 and K103 keep Go: `LT(-3)` past the first token is nil, and `LT(2)` past the last token on channel 1 panics. Added after review R-38to40-4, against `experiments/ref/CommonTokenStreamEdgeCheck.java`: `consume` on a stream not yet initialized, the hidden tokens to the right of the last token and of EOF, and K102 on channel 0 (`seek(10)` on `ab` leaves the index at -1, and `LT(1)` then returns `a`; Java's index is 2 and `LT(1)` is EOF).
- Reason: the file is new
- Behaviour impact: none (not part of the built package)

### D163: the lexer ATN simulator's shape
- Go: `runtime/Go/antlr/v4/lexer_atn_simulator.go` (whole file)
- Java: n/a
- Ballerina: `runtime/Ballerina/lexer_atn_simulator.bal`; `stubs.bal`
- Kind: naming
- Change: Pattern 1 (Q2): the embedded `BaseATNSimulator` is a field `base`, with one-line delegations for `sharedContextCache`, `ATN`, `decisionToDFA` and `getCachedContext`; Go's promoted fields are `self.base.atn` (an `ATN?`, cast where used) and `self.base.decisionToDFA_` (Q7's rename, D115). `NewLexerATNSimulator`'s nested struct literal is `new` plus assignments (section 3.5); `recog` is `Lexer?`, `atn` an `ATN?`, `prevAccept` a `SimState?` (Go's nil pointer, set by the constructor and cast where used), `mergeCache` a `JPCMap2?`. The exported fields `Line`, `CharPositionInLine` and `MatchCalls` are `public` (`line`, `charPositionInLine`, `matchCalls`). The grouped `var` block is three `public int` module variables. `Match` is `'match`; `MatchATN` is `public`. Assigned parameters: `to0` (`addDFAEdge`) and `currentAltReachedAcceptState0` (`closure`); `from` is quoted. Field narrowing (E22): `closure` and `getEpsilonTarget` copy `config.context`, and `accept`, `evaluatePredicate` and the debug print in `closure` copy `l.recog`, to locals; after `closure`'s first block has returned for a nil context, Ballerina rejects Go's second `config.context != nil` test on the narrowed local as a test that can't fail, so that test reads the field. `execATN`'s `if target == nil { target = ... }` is E44's conditional expression. `'\n'` is `10`. `GetTokenName`'s `strings.Builder` is a `string[]` with `sb.Grow(6)` as a comment, and `rune(tt)` is `stringFromRune(toInt32(tt))`. `fmt.Printf("ACTION %v\n", ...)` uses `sprint`, the other `Printf`s concatenation. The `ILexerATNSimulator` stub moves out of `stubs.bal` into this file, unchanged.
- Reason: Q2, Q7, E22, E44, sections 2, 3.4 and 3.5
- Behaviour impact: none

### D164: the match chain returns the exception (Q3b)
- Go: `runtime/Go/antlr/v4/lexer_atn_simulator.go:86-110, 120-139, 141-201, 255-268` (`Match`, `MatchATN`, `execATN`, `failOrAccept`)
- Java: `runtime/Java/src/org/antlr/v4/runtime/atn/LexerATNSimulator.java` `match`, `matchATN`, `execATN`, `failOrAccept`
- Ballerina: `runtime/Ballerina/lexer_atn_simulator.bal` `'match`, `matchATN`, `execATN`, `failOrAccept`; `ILexerATNSimulator.'match`
- Kind: language
- Change: `failOrAccept` returns `newLexerNoViableAltException(...)` where Go panics with it, and the four methods return `int|RecognitionException` (the object type, E40). `execATN` and `'match` pass the result on; `matchATN` returns an exception before its debug print, which Go's panic and Java's throw skip; `'match` calls `input.release(mark)` before each of its two returns (Go's deferred release, and Java's `finally`). `ILexerATNSimulator.'match` already had this signature (D145).
- Reason: Q3b (decided 2026-12-03, option (c)), section 3.3
- Behaviour impact: none: `BaseLexer.safeMatch` (D145) handles the returned exception as Go's `recover` handles the panic. A panic from an action or predicate now passes through `'match` without releasing the mark; it ends the run (K23, Java)

### D165: the deferred restores in evaluatePredicate
- Go: `runtime/Go/antlr/v4/lexer_atn_simulator.go:506-514` `evaluatePredicate`
- Java: `LexerATNSimulator.evaluatePredicate` (`try`/`finally`)
- Ballerina: `runtime/Ballerina/lexer_atn_simulator.bal` `evaluatePredicate`
- Kind: language
- Change: The deferred closure that restores the column, the line and the input position and releases the marker runs after `Sempred` returns, written out before the `return` (Go's code kept as a comment); `Sempred`'s result is held in a local `result` first. Go's closure reads the saved values, which never change, so the order is the same.
- Reason: section 3.3 (`defer`)
- Behaviour impact: none unless the predicate panics: Go's defer (and Java's `finally`) would restore the state before the panic goes on; here it doesn't. A panic in a predicate ends the run (K23)

### D166: the ATN's state and edge mutexes in the lexer simulator
- Go: `runtime/Go/antlr/v4/lexer_atn_simulator.go:101-103, 217-218, 553-554, 588-589` (`atn.stateMu.RLock`, `atn.edgeMu.RLock`, `atn.edgeMu.Lock`, `atn.stateMu.Lock`)
- Java: `LexerATNSimulator.addDFAEdge` (`synchronized (p)`), `addDFAState` (`synchronized (dfa.states)`); `match` and `getExistingTargetState` take no lock
- Ballerina: `runtime/Ballerina/lexer_atn_simulator.bal` `'match`, `getExistingTargetState`, `addDFAEdge`, `addDFAState`
- Kind: language
- Change: Each locked region is a call to a locked method of the object Java locks (the lock decision, PORTING.md section 8; changed 2026-12-04 from `lock` statements in the simulator's methods), with Go's lock call kept as a comment: `'match` reads `s0` with `DFA.getS0Locked` and `addDFAState`'s region is `DFA.addLexerDFAState` (D188, Go's `stateMu`); `getExistingTargetState` reads the edge with `DFAState.getEdgeLocked` and `addDFAEdge` writes it with `DFAState.setEdgeLocked` (D189, Go's `edgeMu`). The module variables that Go's regions read (`LexerATNSimulatorMinDFAEdge`, `LexerATNSimulatorMaxDFAEdge`, `runtimeConfig`) stay in the simulator: the edge index and size are passed in, and the debug print follows the call. The old statements, measured by E57: `getExistingTargetState`'s and `addDFAEdge`'s read module variables, so they were one lock for every ATN; `addDFAState`'s reached module variables through `DFA.get` and `put`, so it too was one lock for every DFA (D166 said, from E55, that it locked the simulator); `'match`'s locked the simulator.
- Reason: Q17 (mutexes), section 3.6, the lock decision (2026-12-04), E42, E47, E55, E57
- Behaviour impact: none in the test driver, which runs one lexer on one strand. With lexers of one grammar running at once: two simulators' `addDFAState` on one DFA exclude each other, as Java's and Go's do, but also exclude every other DFA's (E57); edge reads and writes exclude each other per state, as Java's writes do (Go's `edgeMu` is the ATN's); the read of `s0` locks the DFA and doesn't exclude `addDFAState` (Go's `stateMu.RLock` does; Java takes no lock). Checked in D192's test.

### D167: tests/lexer_atn_simulator_test.bal
- Go: n/a
- Java: `runtime/Ballerina/experiments/ref/LexerAtnSimulatorCheck.java` (local only) printed the expected values
- Ballerina: `runtime/Ballerina/tests/lexer_atn_simulator_test.bal`; `tests/e40_probe_test.bal` changed
- Kind: added
- Change: A `BaseLexer` driving the simulator over `experiments/ref/atn/DLexer.g4`'s serialized ATN (`dLexerATN`) on a text with identifiers, numbers, a string, a comment sent to another channel (non-greedy loop), a mode push and pop, a predicated rule, a non-BMP character, `more`, and two failed matches (one at EOF inside an unterminated string): the errors, the tokens, the simulator's line and column, and every state, accept prediction, action flag and edge of both modes' DFAs, against Java's `LexerInterpreter`; then the same text again over the DFA the first pass built, with the same result. Also `getTokenName` (K109 keeps Go's code point), `copyState`, `reset`, and the simulator alone: a failed match returns the `LexerNoViableAltException` without consuming (Q3b), a match at EOF returns EOF, and with no recognizer predicates count as true. The E40 probe gains `LexerATNSimulator` as an `ILexerATNSimulator` and an `IATNSimulator`. Added after review R-38to40-3 and R-38to40-4 (against `experiments/ref/LexerAtnSimulatorEdgeCheck.java`): the probe gains `CommonTokenStream` as a `TokenStream` and an `IntStream` and `ObjEqComparator` as a `Comparator`; the no-recognizer check matches `kw` in mode 0 (ID, which wins the tie by rule order) and checks that KW's alternative reaches the DFA states, which shows its predicate counted as true (the old check matched `kw` in mode 1, where no predicate is); and a lexer for `experiments/ref/atn/ELexer.g4` that records its actions and predicates runs a fragment rule call with an ignored action, a non-greedy loop, a speculative predicate reading the text, line and column (true, then false on line 2, on a state whose edge it suppressed), `more` over a cached start state, the same text again over the DFA, and a pass that starts in mode 1.
- Reason: the file is new
- Behaviour impact: none (not part of the built package)


### D168: `setTokenFactory` is public
- Go: `runtime/Go/antlr/v4/token_source.go:15` `TokenSource.setTokenFactory`; `runtime/Go/antlr/v4/lexer.go:162` `(*BaseLexer).setTokenFactory`
- Java: `runtime/Java/src/org/antlr/v4/runtime/TokenSource.java:73` and `Lexer.java:199` `setTokenFactory` (public)
- Ballerina: `runtime/Ballerina/token_source.bal` `TokenSource.setTokenFactory`; `runtime/Ballerina/lexer.bal` `BaseLexer.setTokenFactory`; the test double `FakeTokenSource` in `tests/token_test.bal`
- Kind: language
- Change: Both are `public`, as in Java, where Go's are unexported. A class in another module can't include an object type that has a non-public method (Q2, constraint 4), so a generated lexer couldn't include `*antlr:Lexer`, which includes `*TokenSource`.
- Reason: Q2 for the generated lexer (decided 2026-12-03, option (a))
- Behaviour impact: none; other modules can now call `setTokenFactory`, as Java code can

### D169: the lexer simulator's `reset` is public
- Go: `runtime/Go/antlr/v4/lexer_atn_simulator.go:24` `ILexerATNSimulator.reset`, `:112` `(*LexerATNSimulator).reset`
- Java: `runtime/Java/src/org/antlr/v4/runtime/atn/LexerATNSimulator.java:123` `reset` (public)
- Ballerina: `runtime/Ballerina/lexer_atn_simulator.bal` `ILexerATNSimulator.reset`, `LexerATNSimulator.reset`; the test double `FakeLexerSim` in `tests/lexer_test.bal`
- Kind: language
- Change: Both are `public`, as in Java, so a simulator in another module (the test suite's `PositionAdjustingLexerATNSimulator`, `Go.test.stg:167-182`) can include `*antlr:ILexerATNSimulator` or delegate `reset` (Q2, constraint 4).
- Reason: Q2 for the generated lexer (decided 2026-12-03, option (a))
- Behaviour impact: none

### D170: `BaseLexer.base` is public
- Go: `runtime/Go/antlr/v4/lexer.go:32` `BaseLexer`'s embedded `*BaseRecognizer` (exported through embedding)
- Java: n/a (`Lexer extends Recognizer`)
- Ballerina: `runtime/Ballerina/lexer.bal` `BaseLexer.base`
- Kind: language
- Change: The field that stands for Go's embedded `*BaseRecognizer` (D144) is `public`, so generated code can set `base.base.ruleNames`, `literalNames`, `symbolicNames` and `grammarFileName` as `Go.stg:1563-1566` sets the promoted fields (Q2, constraint 5). Go's embedded field is exported because its type name is.
- Reason: Q2 for the generated lexer (decided 2026-12-03, option (a))
- Behaviour impact: none

### D171: `BallerinaTarget`: names, reserved words and file names
- Go: `tool/src/org/antlr/v4/codegen/target/GoTarget.java`
- Java: `tool/src/org/antlr/v4/codegen/target/JavaTarget.java`
- Ballerina: `tool/src/org/antlr/v4/codegen/target/BallerinaTarget.java`
- Kind: language
- Change: The reserved words are 99 words, escaped with `Target`'s trailing `_`: the 97 the Ballerina 2201.14.2 compiler rejects as a local, a field and a method name (E51), and `init` and `self`, which compile there but fail inside a class (a non-void method named `init` is a constructor; a local or parameter named `self` redeclares `self`; added 2026-12-04, review R-3a-3, E51's correction). With them, a mode or channel named `init` or `self` gains the `_` too (`<Lexer>init_`, and `init_` in `modeNames`, as `match` does); token and rule names of a lexer start upper-case, so they're unaffected; Go's list adds Go's keywords and predeclared names, its `RuleContext` method names, `rule`, `parserRule`, `action`, `start`, `stop`, `exception`, `sempred`, `precpred` and `addErrorListener`, which guard generated parser code (Q22's open part, phase 3b). Lexer constants carry the lexer's name as a prefix (`ModesTAG`), so a reserved mode or channel name only gains the `_` (`Modesmatch_`, `Modeserror_`). The file names are `Target`'s defaults, `<Grammar>.bal` for a lexer grammar and `<Grammar>Lexer.bal` / `<Grammar>Parser.bal` for a combined one, where Go writes `<grammar>_lexer.go`; and there is no `gofmt` step.
- Reason: Q22 (decided 2026-12-03, option (a)), Q12, E51
- Behaviour impact: none at run time; the generated names differ from Go's

### D172: `BallerinaTarget`: string escapes
- Go: `UnicodeEscapes.java:24-29` (Go's `\u%04X` / `\U%08X`), `Target.java:165-323` (inherited by `GoTarget`)
- Java: the same `Target` methods, `UnicodeEscapes`' default case
- Ballerina: `BallerinaTarget.getTargetCharValueEscape`, `appendUnicodeEscapedCodePoint`, `getTargetStringLiteralFromString`, `getTargetStringLiteralFromANTLRStringLiteral`
- Kind: language
- Change: Generated string literals use only `\t`, `\n`, `\r`, `\"`, `\\` and `\u{X}` (E15): `\b` and `\f` in a grammar literal become `\u{8}` and `\u{C}`, other control characters, backslashes outside escapes and characters from U+007F up `\u{X}`, and a surrogate code point, which a Ballerina string can't hold, U+FFFD. A single quote is not escaped. `getTargetStringLiteralFromString` passes the code point to the escape (`Target.java:181` passes its index, Q13). After a backslash, `getTargetStringLiteralFromANTLRStringLiteral` advances by the escaped character's `char` count, where `Target.java:258` advances by one (added 2026-12-04, review R-3a-5; unreachable from a valid grammar, since the tool rejects an escaped supplementary character with `error(156)`). An escaped double quote in a grammar literal stays escaped (`Target` would write a bare `"`). Literal names (`escapeSpecial`), whose value is itself the escaped text, keep Java's and Go's text: `\\u00E9` and Go's `\\U0001F600`, so the names read `'\u00E9'` and `'\U0001F600'` as in Go (K112); `\b` and `\f` stay `\\b`, `\\f`. `Target.java`, `UnicodeEscapes.java` and other targets are unchanged.
- Reason: Q13, E15, K112
- Behaviour impact: none; the phase 3a checks' `Esc` lexer (`experiments/phase3a_checks`) gives Java's literal names and tokens, except the name of the non-BMP literal (K112)

### D173: `BallerinaTarget`: the `uncap` format and 64-bit words
- Go: n/a (`Go.stg` uses `format="cap"` for Go's exported names, and writes a bitset word as Go's signed literal)
- Java: n/a
- Ballerina: `BallerinaTarget.loadTemplates`, `BallerinaStringRenderer`, `BallerinaLongRenderer`
- Kind: added
- Change: The string renderer gains a format `uncap` (the first code point lower-cased, with `Locale.ROOT`; changed 2026-12-04, review R-3a-5: with the JVM's default locale, `I` became `ı` under a Turkish locale, and a leading supplementary character was split), for Go's exported names that the naming rule lower-cases (`<Grammar>Init` becomes `dLexerInit` for a lexer named `DLexer`). A `long` (an inline bitset word, `TestSetInline.Bitset.getCalculated`) with bit 63 set renders as `int:MIN_VALUE` or `(int:MIN_VALUE | n)`, never as the negative literal, which Ballerina rejects (E17, section 3.8).
- Reason: section 2 (names), section 3.8, E17
- Behaviour impact: none

### D174: the lexer file's imports and header
- Go: `Go.stg:1450-1483` `LexerFile`
- Java: `Java.stg:926-942` `LexerFile`
- Ballerina: `Ballerina.stg` `LexerFile`
- Kind: language
- Change: No package clause (a Ballerina module is its folder, so `-package` has no effect), and no `sync` and `unicode` imports with their `var _ = ...` uses: an unused import is an error (E21). `import antlr/antlr4 as antlr;` (Q1) and `import ballerina/io;` (D186, kept used by `type <lexer.name>IoUsed io:Printable;`, like Go's `fmt`) are always emitted; a grammar `@header` must not import `ballerina/io` again (`redeclared import module`; `experiments/phase3a_checks/bal/Acts.g4` was updated to drop it). The grammar's `@includes` go before those imports and its `@header` right after them, so a header may hold more imports (Ballerina wants all imports before other declarations).
- Reason: E21, Q1
- Behaviour impact: none

### D175: the generated lexer class (Q2)
- Go: `Go.stg:1485-1495, 1554-1570` `Lexer` (the struct and `New<Lexer>`), `:292-347` `dumpActions`, `:352-381` `RuleActionFunction`, `RuleSempredFunction`
- Java: `Java.stg:944-1009` `Lexer`
- Ballerina: `Ballerina.stg` `Lexer`, `lexerDelegations`, `dumpActions`, `RuleActionFunction`, `RuleSempredFunction`
- Kind: language
- Change: The struct embedding `*antlr.BaseLexer` is a class that includes `*antlr:Lexer` and holds `public antlr:BaseLexer base = new`, which `new<Lexer>` replaces with `antlr:newBaseLexer(input)` (a field default can't call it, E43); the 30 `Lexer` methods it doesn't override are one-line delegations to `base`, and `action` and `sempred` are overridden only when the grammar has actions or predicates, as Go defines them. `new<Lexer>` sets `l.base.virt = l`, which `Go.stg` doesn't (Go's `Virt` stays the `BaseLexer`), so `BaseLexer`'s calls through `virt` reach the generated lexer, as Java's virtual calls do; it passes `l` to `antlr:newLexerATNSimulator` as Go passes `l`, and sets the rule, literal and symbolic names and the grammar file name on `l.base.base` (D170). Go's methods outside the struct (`Action`, `Sempred`, `<Rule>_Action`, `<Rule>_Sempred`) are inside the class, before the module-level declarations that Go writes first. `<Rule>_Action` and `<Rule>_Sempred` drop Go's `format="cap"`, which only exported them (lexer rule names start upper-case anyway, and Java's are private), and both are non-public; the dispatch calls them by the name they are defined with, `<f.escapedName>_Action` and `<f.escapedName>_Sempred` (fixed 2026-12-04, review R-3a-1: the template called `<f.name>`, which differs for a parser rule named after a reserved word), where Go calls `<f.name>_Action` but defines `<r.escapedName; format="cap">_Action`. `New<Lexer>` is `new<Lexer>`, `<Lexer>Init` is `<lexer>Init` (D173), and the receivers `l` and `p` are `self`. `channelNames` and `modeNames` stay non-public fields (K111). Go's `superClass` option is kept as Go has it (the field's type), which, as in Go, doesn't build with `newBaseLexer`.
- Reason: Q2 for the generated lexer (decided 2026-12-03, option (a)), section 2, E43
- Behaviour impact: with `virt` set and `@members` inside the class (D185), a lexer's `@members` can override any of the 30 delegated `Lexer` methods (including `nextToken` and `emit`, reached via `virt`), matching Java; otherwise `emit` delegates to `BaseLexer.emit`, so the tokens are Go's (E51)

### D176: the lexer's static data
- Go: `Go.stg:1497-1552` `<Grammar>LexerStaticData`, `<grammar>LexerInit`, `<Lexer>Init`
- Java: `Java.stg:944-1041` (static fields and the static initializer)
- Ballerina: `Ballerina.stg` `Lexer`, `SerializedATN`
- Kind: language
- Change: Go's package-level variable of an anonymous struct type is a public module variable of an inline closed record type with Go's zero values as field defaults; the exported fields lower-case their first letter, and the name lists that Go leaves nil when the grammar has none are `string[]?` with `()`, as `BaseRecognizer`'s are. Go's `sync.Once` is a `boolean once`, tested and set under `lock` (section 3.6), after the initializer returns. `staticData := &...` is `var staticData = ...` (records are reference values). Lists have no trailing comma; the serialized ATN is an `int[]` literal (Go's `[]int32`). `make([]*antlr.DFA, n)` filled by index is an empty `antlr:DFA[]` filled with `push`, in the same order (section 3.5).
- Reason: section 3.6, section 3.5, E33
- Behaviour impact: none

### D177: the action and predicate dispatch
- Go: `Go.stg:295-311, 323-341, 353-363, 370-380`
- Java: `Java.stg:369-394, 406-429`
- Ballerina: `Ballerina.stg` `dumpActions`, `RuleActionFunction`, `RuleSempredFunction`
- Kind: language
- Change: Each `switch` is a `match` statement with one arm per case and `_` for `default`; `panic("..." + fmt.Sprint(i))` is `panic error("..." + i.toString())`; the predicate's `return <expr>` gains `;`. A `break` in user action code would leave the `match` arm's enclosing loop, as section 3.7 warns; the dispatch has none. The defaults panic as Go's do (K110). The parser branch (a context cast for parser rules), which `Go.stg` never uses because only `Lexer` calls `dumpActions`, is ported as an optional local and a cast.
- Reason: section 3.7, K110
- Behaviour impact: none

### D178: the lexer constants
- Go: `Go.stg:1571-1606`
- Java: `Java.stg:952-963` (corrected 2026-12-04, review R-3a-4)
- Ballerina: `Ballerina.stg` `Lexer`
- Kind: language
- Change: Each grouped `const ( ... )` is one `public const int` per name, in the same order, with Go's comments; the modes' `iota + 1` is the explicit value, `<i>` over the modes after the default one (section 2, section 3.8).
- Reason: section 2 (grouped constants, `iota`), section 3.8
- Behaviour impact: none

### D179: lexer commands, bitset tests and parser placeholders
- Go: `Go.stg:901-907` (the `Lexer*Command` templates), `:762-790` (`TestSetInline` and its helpers), and the parser, listener and visitor templates
- Java: `Java.stg:732-739`, `:650-678`
- Ballerina: `Ballerina.stg`
- Kind: language
- Change: The lexer commands, which the tool uses only when it can't turn a command into a lexer action (an unresolved name, after reporting an error), are Ballerina statements on `self`: `self.skip();`, `self.setType(<arg>);`, and `_ = self.popMode();`, since a value can't be dropped silently; Go writes `p.Skip()` and the like, which don't compile in a Go lexer either. `TestSetInline` uses `~0x3f` for Go's `^0x3f`, plain `1 << x` for `int64(1) << x`, and D173's word renderer. The parser, listener and visitor templates (listed in PORT_ORDER.md, phase 3b) keep Go's names and parameters, which the tool fills, and render `BALLERINA_TARGET_TEMPLATE_NOT_PORTED_<template>`; the file templates write a header, a comment and a declaration `notPorted_<template>` using that symbol, so a generated parser, listener or visitor fails to compile with `undefined symbol` (the declaration is named per template since 2026-12-04, review R-3a-6: with one name, a combined grammar's files in one package also reported `redeclared symbol`). `GoTypeMap` and Go's `initValue`, which names a `javaTypeInitMap` that `Go.stg` doesn't define, are left to phase 3b.
- Reason: E17, section 3.8; phase 3a's scope
- Behaviour impact: none for lexers; parsers can't be generated yet

### D180: a long serialized ATN is split into string segments
- Go: `Go.stg:1615-1619` `SerializedATN` (one `[]int32` literal)
- Java: `Java.stg:1011-1038` `SerializedJavaATN`, `SerializedJavaATN.java` (string segments of `JavaTarget.getSerializedATNSegmentLimit`)
- Ballerina: `BallerinaTarget.getSerializedATNSegmentLimit`, `SerializedATNAdaptor`; `Ballerina.stg` `Lexer`, `SerializedATNSegments`
- Kind: language
- Change: An ATN of at most 5000 ints is one `int[]` literal, as in Go. A longer one is split into segments of 5000 ints, each a string of decimal ints returned by a function `<grammar>LexerSerializedATNSegment<i>`; `<grammar>LexerSerializedATN()` decodes them with `<grammar>LexerSerializedATNDecode` (``re `,`.split`` and `int:fromString`) and joins them, and `<grammar>LexerInit` assigns its result. The tool's `SerializedATN` model has no segments (only `SerializedJavaATN` has), so `BallerinaTarget` registers a model adaptor that adds a `segments` property; the model class is unchanged.
- Reason: E54: a large ATN as `int[]` literals overflows the class file's constant pool (`file is too large`), whether in one literal or in segments
- Behaviour impact: none; the `AtnStatesSizeMoreThan65535` lexer (669k ints) builds in about 6 s and prints Java's tokens. Decoding adds about 0.5 s to the first `new<Lexer>` for that size; ATNs of at most 5000 ints are unchanged

### D181: `newFileStream` reads bytes and decodes them as Java does
- Go: `runtime/Go/antlr/v4/file_stream.go:21-62` `NewFileStream` (`os.Open`, `Stat`, the `ReadRune` loop)
- Java: `runtime/Java/src/org/antlr/v4/runtime/CharStreams.java:104-115, 172` `fromFileName`, `fromChannel` (the JVM's UTF-8 decoder with `CodingErrorAction.REPLACE`)
- Ballerina: `runtime/Ballerina/file_stream.bal` `newFileStream`; `runtime/Ballerina/goutil.bal` `decodeUtf8`, `isUtf8Continuation`, `isMalformed3Prefix`, `isMalformed4Prefix`; `runtime/Ballerina/tests/file_stream_test.bal` `fileStreamDecodesAsJava`
- Kind: java-over-go
- Change: `io:fileReadBytes(fileName)` replaces D40's `io:fileReadString`, which turns `\r\n` and a lone `\r` into `\n` and drops one final line end (E53). Valid UTF-8 takes the native `string:fromBytes(data).toCodePointInts()` fast path (added 2026-12-04, review R-4a-8: verified 0 diffs across 15,084 fuzz/edge cases against Java's U+FFFD-free boundary and ~44× faster on 1 MB ASCII / ~5.7× on 1 MB non-BMP); malformed UTF-8 falls back to `decodeUtf8`, a port of `sun.nio.cs.UTF_8.Decoder.decodeArrayLoop` and `malformedN` over the whole input: one U+FFFD for each malformed sequence the JVM reports, with Java's lengths (a truncated prefix is one sequence, an encoded surrogate is one sequence of 3 bytes, an overlong `E0 80` or `F0 8F` prefix and a lead byte from `F5` are one byte each), and one U+FFFD for a sequence cut short by the end of the input. Java decodes 4096 bytes at a time, which gives the same result. The `io:Error` of a failed read is still returned (K44).
- Reason: E53, K43, K44 (decided 2026-12-04, phase 4a: option (a))
- Behaviour impact: a descriptor input's final `\n` and every `\r` now reach the lexer, as in Java and Go (`LexerExec/LineSeparatorCrLf`, and every multi-line input's last token position). Checked in `fileStreamDecodesAsJava` against `experiments/ref/FileStreamCheck.java` on line ends, the E36 inputs, 33 inputs covering each branch of the decoder, and three sequences across Java's 4096-byte boundary.

### D182: `CharStream` redeclares `IntStream`'s methods
- Go: `runtime/Go/antlr/v4/char_stream.go:5-12` `CharStream` (embeds `IntStream`)
- Java: `runtime/Java/src/org/antlr/v4/runtime/CharStream.java` (`extends IntStream`)
- Ballerina: `runtime/Ballerina/char_stream.bal` `CharStream`
- Kind: language
- Change: Declares `IntStream`'s eight methods (`consume`, `LA`, `mark`, `release`, `index`, `seek`, `size`, `getSourceName`) again inside `CharStream`, alongside `*IntStream`.
- Reason: E52, E56, section 3.2 (decided 2026-12-04, phase 4a: option (a′)): once the runtime's compiled BIR is cached, callers in another module fail with `undefined method` when calling an included method through the child object type
- Behaviour impact: none; callers in other modules can call `IntStream` methods directly on `antlr:CharStream` on cached builds

### D183: `TokenStream` redeclares `IntStream`'s methods
- Go: `runtime/Go/antlr/v4/token_stream.go:7-21` `TokenStream` (embeds `IntStream`)
- Java: `runtime/Java/src/org/antlr/v4/runtime/TokenStream.java` (`extends IntStream`)
- Ballerina: `runtime/Ballerina/token_stream.bal` `TokenStream`
- Kind: language
- Change: Declares `IntStream`'s eight methods again inside `TokenStream`, alongside `*IntStream`.
- Reason: E52, E56, section 3.2 (decided 2026-12-04, phase 4a: option (a′))
- Behaviour impact: none; callers in other modules can call `IntStream` methods directly on `antlr:TokenStream` on cached builds

### D184: `Lexer` and `ILexerATNSimulator` cannot redeclare included methods
- Go: `runtime/Go/antlr/v4/lexer.go:11-29` `Lexer`; `runtime/Go/antlr/v4/lexer_atn_simulator.go:19-30` `ILexerATNSimulator`
- Java: `runtime/Java/src/org/antlr/v4/runtime/Lexer.java`; `runtime/Java/src/org/antlr/v4/runtime/atn/LexerATNSimulator.java`
- Ballerina: `runtime/Ballerina/lexer.bal` `Lexer`; `runtime/Ballerina/lexer_atn_simulator.bal` `ILexerATNSimulator`
- Kind: language
- Change: Neither type redeclares its included parent methods (`TokenSource`/`Recognizer` on `Lexer`, `IATNSimulator` on `ILexerATNSimulator`), because doing so breaks the runtime build with 70 E40-style errors (E56). Callers in other modules that need an included method (such as `decisionToDFA` on `ILexerATNSimulator`) assign the value to the parent object type (`antlr:IATNSimulator`) and call it there.
- Reason: E52, E56, section 3.2 (decided 2026-12-04, phase 4a: option (a′))
- Behaviour impact: none; assignability to the parent object types is preserved on cached builds

### D185: lexer `@members` inside the class, `@definitions` at module level, and delegation omission
- Go: `Go.stg:1607-1610` `Lexer` (`@members` at package level; `@definitions` ignored)
- Java: `Java.stg:981` `Lexer` (`@members` inside the lexer class)
- Ballerina: `Ballerina.stg` `Lexer`, `lexerDelegations`; `BallerinaTarget.LexerAdaptor`
- Kind: language
- Change: `Lexer` renders `<namedActions.members>` inside the lexer class (after `lexerDelegations`), matching Java, because Ballerina has no methods outside a class; and renders `<namedActions.definitions>` at module level (as `Dart.stg` does) for helper classes and functions. `BallerinaTarget` registers `LexerAdaptor` on `Lexer.class`, exposing a cached `memberMethods` map computed by a single-pass lexical/brace-depth scanner over `@members` (skipping `//` comments, `"..."` strings, `` `...` `` templates, and nested `{...}` bodies, and stripping leading `'` from quoted names; hardened from the initial 2-regex scan in review R-4a-2), and `lexerDelegations` omits any delegated method (including default `action`/`sempred`) whose name is in `memberMethods`, so `@members` can override `nextToken`, `emit`, or any other `Lexer` method.
- Reason: phase 4a decision (2026-12-04, option (a)): needed for `LexerExec/PositionAdjustingLexer`
- Behaviour impact: `@members` fields are instance fields on the lexer class (accessed through `self`), and `@members` methods can override delegated `Lexer` methods (`experiments/phase3a_checks/bal/Acts.g4` updated to use `self.count`)

### D186: `LexerFile` always imports `ballerina/io`
- Go: `Go.stg:1459-1476` `LexerFile` (always imports `"fmt"`, kept used by `var _ = fmt.Printf`)
- Java: `Java.stg:926-942` (`System.out` needs no import)
- Ballerina: `Ballerina.stg` `LexerFile`
- Kind: language
- Change: `LexerFile` always imports `ballerina/io` right after `import antlr/antlr4 as antlr;` and keeps the import used with a non-public `type <lexerFile.lexer.name>IoUsed io:Printable;` (fixed from `<lexer.name>IoUsed` in review R-4a-1 so a lexer and parser in one module don't clash). Updates D174.
- Reason: phase 4a decision (2026-12-04, option (a)): lexer test actions call `io:println`/`io:print` without a grammar `@header`
- Behaviour impact: none; grammars must not import `ballerina/io` again in `@header` (`redeclared import module`; `experiments/phase3a_checks/bal/Acts.g4` updated)

### D187: phase 4a runtime-testsuite lexer harness (`Ballerina.test.stg`, `Test.bal.stg`, `BallerinaRunner`)
- Go: `runtime-testsuite/resources/org/antlr/v4/test/runtime/templates/Go.test.stg`, `helpers/Test.go.stg`, `test/org/antlr/v4/test/runtime/go/GoRunner.java`, `GoRuntimeTests.java`
- Java: `Java.test.stg`, `JavaRunner.java`
- Ballerina: `runtime-testsuite/resources/org/antlr/v4/test/runtime/templates/Ballerina.test.stg`, `helpers/Test.bal.stg`, `test/org/antlr/v4/test/runtime/ballerina/BallerinaRunner.java`, `BallerinaRuntimeTests.java`
- Kind: language
- Change: Ports the 11 lexer test templates (`writeln`, `write`, `False`, `True`, `Column`, `Text`, `TextEquals`, `PlusText`, `TokenStartColumnEquals`, `PositionAdjustingLexerDef`, `PositionAdjustingLexer`) and `Test.bal.stg`'s lexer branch, with `BALLERINA_TEST_TEMPLATE_NOT_PORTED_<name>` (or `import BALLERINA_TEST_TEMPLATE_NOT_PORTED_<name>;` for grammar-top-level templates, review R-4a-6) / `BALLERINA_TEST_DRIVER_PARSER_NOT_PORTED` placeholders for phase 4b. `PositionAdjustingLexer` overrides `nextToken` and `emit` inside `@members` (D185) and defines `isIdentifierChar` (``re `[\p{L}\p{Nd}_]` ``) and `PositionAdjustingLexerATNSimulator` (delegating to `antlr:LexerATNSimulator`) in `@definitions`; both `PositionAdjustingLexer.nextToken` and `Test.bal.stg`'s `showDFA` assign the interpreter to `antlr:IATNSimulator` per E52/E56 (D184). `BallerinaRunner` keeps default file names (Q12), returns extension `"bal"` (Q16), serializes `bal pack` (deleting any stale `.bala` first), `bal push --repository=local`, and a single-threaded BIR warmup build in a per-JVM folder under a `FileLock` (`init.lock`) in `initRuntime()` (preventing parallel `bal build` races on the local BIR cache; review R-4a-4/R-4a-5), compiles each test with a unique package name via `bal build --offline` under a semaphore of `min(8, max(2, cores / 2))` (overridable via `-Dantlr-ballerina-jobs`, review R-4a-9) checking build output for `ERROR [`, `(?m)^error:\s`, and `ballerina: ` (E33, R-4a-4), and executes the fat jar on the bundled JRE (supporting macOS `Contents/Home/bin/java`, newest-first `jdk-*` ordering, bare `-Dantlr-ballerina-exec`, and `JAVA_HOME` fallback; review R-4a-3) with UTF-8 stdout/stderr (Q19).
- Reason: Q12, Q16, Q19, E33, E52, E56, phase 4a decisions (2026-12-04)
- Behaviour impact: none for lexers; all 68 M1 lexer tests pass (`CompositeLexers` 2, `LexerExec` 46, `SemPredEvalLexer` 8, `LexerErrors` 12) with 0 `Ignore` lines; parser tests fail to compile with the placeholder symbols until phase 4b

### D188: the DFA's locked methods
- Go: `runtime/Go/antlr/v4/lexer_atn_simulator.go:101-103, 588-611` (`atn.stateMu`)
- Java: `runtime/Java/src/org/antlr/v4/runtime/atn/LexerATNSimulator.java` `addDFAState` (`synchronized (dfa.states)`); `match` reads `dfa.s0` without a lock
- Ballerina: `runtime/Ballerina/dfa.bal` `DFA.getS0Locked`, `DFA.setS0Locked`, `DFA.addLexerDFAState`
- Kind: added
- Change: Three methods that each hold a `lock` statement: `getS0Locked` returns `getS0()`, `setS0Locked` writes `setS0(s)` (added 2026-12-04, review R-2b-3, closing the lock-domain split with `getS0Locked`), and `addLexerDFAState(proposed, configs, suppressEdge)` is the body of Go's locked region in `addDFAState` (look the state up, else number it, make `configs` read-only and put it; publish `s0` afterward through `setS0Locked` unless the edge is suppressed), moved from the simulator unchanged with `dfa` as `self` and the parameter `proposed` renamed `proposed0` (section 2). Go has the regions inline under the ATN's `stateMu`.
- Reason: the lock decision (PORTING.md section 8, 2026-12-04), section 3.6, review R-2b-3
- Behaviour impact: none on one strand. `getS0Locked` and `setS0Locked` reach no module variable and both lock the DFA itself (establishing a happens-before edge for publishing `s0`, replacing Java's `volatile s0`, without nesting locks); `addLexerDFAState` reaches module variables through `get` and `put` and locks those, so it excludes every DFA's `addLexerDFAState` (E57). Checked in D192's test.

### D189: the DFA state's locked edge methods
- Go: `runtime/Go/antlr/v4/lexer_atn_simulator.go:217-222, 553-561`, `parser_atn_simulator.go:329-335, 1568-1573` (`atn.edgeMu`)
- Java: `LexerATNSimulator.addDFAEdge` and `ParserATNSimulator.addDFAEdge` (`synchronized (from)`); `getExistingTargetState` takes no lock
- Ballerina: `runtime/Ballerina/dfa_state.bal` `DFAState.getEdgeLocked`, `DFAState.setEdgeLocked`
- Kind: added
- Change: `getEdgeLocked(i)` returns edge `i`, or nil when the state has no edges or `i` is past their end; `setEdgeLocked(i, edge, size)` gives the state `size` empty edges when it has none, then sets edge `i`. Each holds a `lock` statement that reaches no module variable, so it locks the state. The lexer's region tests only for no edges, since its edge arrays always have every index it reads; the end test is the parser's (file 48), so the lexer never takes that branch.
- Reason: the lock decision (2026-12-04), section 3.6
- Behaviour impact: none on one strand; edge reads and writes on one state exclude each other and those on other states don't (E57). Checked in D192's test.

### D190: setPrecedenceStartState locks s0
- Go: `runtime/Go/antlr/v4/dfa.go:78-86` `(*DFA).setPrecedenceStartState`
- Java: `runtime/Java/src/org/antlr/v4/runtime/dfa/DFA.java` `setPrecedenceStartState` (`synchronized (s0)`)
- Ballerina: `runtime/Ballerina/dfa.bal` `DFA.setPrecedenceStartState`; `runtime/Ballerina/dfa_state.bal` `DFAState.setPrecedenceEdgeLocked`
- Kind: java-over-go
- Change: The growth of `s0.edges` and the write are `s0`'s method `setPrecedenceEdgeLocked(precedence, startState)`, which holds the `lock` statement and returns whether it grew the edges; `setPrecedenceStartState` then calls `setS0(s0)`, Go's `d.setS0(d.getS0())`, which Go calls after the growth and before the write and which stores the same state.
- Reason: K75 (decided 2026-12-03), the lock decision (2026-12-04)
- Behaviour impact: it excludes the simulators' edge writes on `s0` (D189), as Java's `synchronized (s0)` and `synchronized (from)` exclude each other; before, it locked the DFA and an edge write on `s0` could be lost (D192: 111 to 114 of 3128 per run)

### D191: the context cache's locked method
- Go: `runtime/Go/antlr/v4/atn_simulator.go:21-29` (no lock)
- Java: `runtime/Java/src/org/antlr/v4/runtime/atn/ATNSimulator.java` `getCachedContext` (`synchronized (sharedContextCache)`)
- Ballerina: `runtime/Ballerina/prediction_context_cache.bal` `PredictionContextCache.getCachedContextLocked`; `runtime/Ballerina/atn_simulator.bal` `BaseATNSimulator.getCachedContext`
- Kind: added
- Change: `getCachedContextLocked(context)` holds the `lock` statement around the new `VisitRecord` and the call to `getCachedBasePredictionContext` with the cache itself, the region that `getCachedContext` held before (D116).
- Reason: K68 (decided 2026-12-03), the lock decision (2026-12-04)
- Behaviour impact: none on one strand. The body reaches module variables, so the statement locks those: it excludes every cache's `getCachedContextLocked`, not only this cache's (E57), as the old statement already did. Checked in D192's test (one strand).

### D192: tests/lock_test.bal
- Go: n/a
- Java: n/a (the expected results are Java's: no lost update under `synchronized`)
- Ballerina: `runtime/Ballerina/tests/lock_test.bal`
- Kind: added
- Change: Two tests on parallel strands (`inParallel`, with `@strand {thread: "any"}`, whose two deprecation warnings are the allowed exception, section 3.6): two lexer simulators that share one DFA add 30000 distinct states each, and the DFA ends with 60000 states numbered 0 to 59999; and `setPrecedenceStartState` grows a precedence DFA's `s0.edges` 3000 times while a lexer simulator's `addDFAEdge` writes 20 rounds of its 128 edges, and no write is lost. A third test checks each locked method (including `setS0Locked`, review R-2b-3) on one strand. Measured in three runs each: the first test lost no state before the lock decision either (the old statement locked module variables, E57), and about 5900 of 6000 states (at 3000 per strand) with no `lock`; the second lost 111 to 114 writes per run before, none after.
- Reason: the lock decision (2026-12-04) asks for a test of the exclusion
- Behaviour impact: none (not part of the built package)

### D193: the rewrite operations' embedded base, distinct classes and buffer
- Go: `runtime/Go/antlr/v4/tokenstream_rewriter.go:96-267` `RewriteOperation`, `BaseRewriteOperation`, `InsertBeforeOp`, `InsertAfterOp`, `ReplaceOp` and their constructors
- Java: n/a
- Ballerina: `runtime/Ballerina/tokenstream_rewriter.bal`
- Kind: language
- Change: The embedded `BaseRewriteOperation` of the three operations is a field `base`, built in each constructor (Go's nested struct literal), with one-line delegations of the ten getters and setters; Go's reads of promoted fields (`iop.index`, `rop.text`) go through `base` or the getters. `InsertBeforeOp`, `InsertAfterOp` and `ReplaceOp` are `distinct class`: `reduceToSingleOperationPerIndex` tells them apart with type assertions, and the first two have identical members, so without `distinct` each would pass the other's `is` test (E41); `BaseRewriteOperation` is never tested and stays plain. Zero-argument `String()` is renamed `toString()` on `RewriteOperation`, `BaseRewriteOperation`, `InsertBeforeOp`, `InsertAfterOp` and `ReplaceOp` (Q7). `Execute(*bytes.Buffer)` is `execute(string[] buffer)` (section 3.4), and the base's blank parameter is `_p1`. The object type's unnamed parameters of `SetIndex`, `SetText`, `SetOpName` and `SetTokens` (`tokenstream_rewriter.go:108-111`) take the implementation's names (`val`, `s`, `s`, `t`). `stream` and `rollback` are keywords and are quoted; `delete` and `replace` are not. Go's `programs` holds `RewriteOperation?[]`, since the reduction sets entries to nil; a missing program in `GetText` is `[]` (Go's nil slice), and its map of index to operation is keyed by `index.toString()` (section 3.5). The three-clause loops with the compound condition `j < i && j < len(rewrites)` are `while` loops with `j += 1` before each `continue` (section 3.7, `tokenstream_rewriter.go:572, 623`). Go's file-level `min` and `max` are module functions; nothing else uses them. `GetTokenStream` returns the stream with a cast (D144), and the operations' `GetTokens` returns `TokenStream?`.
- Reason: section 3.2 (Pattern 1), section 3.5 (type-tested families, maps, nil slices), section 3.7, Q6, E41, E7
- Behaviour impact: none

### D194: rewrite texts are Java's nullable texts, and a replace absorbs an insert-after (K22)
- Go: `runtime/Go/antlr/v4/tokenstream_rewriter.go:114-125, 193-267, 378-396, 445-485, 537-643`
- Java: `runtime/Java/src/org/antlr/v4/runtime/TokenStreamRewriter.java` `RewriteOperation.text`, `InsertBeforeOp.execute`, `ReplaceOp`, `delete`, `getText`, `reduceToSingleOperationPerIndex`, `catOpText`
- Ballerina: `runtime/Ballerina/tokenstream_rewriter.bal`
- Kind: java-over-go
- Change: An operation's text is `string?`, with nil for Java's null; the getters, setters, inserts and replaces take `string?`, and the deletes pass nil where Go passed `""`. Each place where Go tests or uses `""` for null follows Java: a replace writes its text only when it is not nil, prints as a delete when it is nil, and two overlapping replaces combine only when both texts are nil (`""` texts overlap and fail, as in Java); the inserts and `GetText`'s trailing inserts write `"null"` for a nil text (Java's `StringBuilder.append(Object)`), through a helper `textOrNull`; the texts of combined inserts are joined with Java's `catOpText` (added), which reads nil as `""`; and folding an insert into a replace at the same index casts the insert's text with `<string>`, which fails on nil as Java's `iop.text.toString()` does. When walking the replaces, the prior inserts that a replace wipes or absorbs include the `InsertAfterOp`s, as Java's `getKindOfOps(rewrites, InsertBeforeOp.class, i)` returns that subclass; Go tested only `*InsertBeforeOp`, so an insert after the token before a replace survived and the map building failed with `should only be one op per index`.
- Reason: K22 (decided 2026-11-30)
- Behaviour impact: `insertAfter(i-1, x)` followed by `replace(i, j, y)` gives `xy` in place of the range instead of a panic; an insert or replace with `""` is no longer a delete. No descriptor uses the rewriter. Checked in D197's test.

### D195: a rewrite operation prints its token with toString
- Go: `runtime/Go/antlr/v4/tokenstream_rewriter.go:171-178, 260-267` (`fmt.Sprintf("<%s@%d:\"%s\">", op.opName, op.tokens.Get(op.GetIndex()), op.text)` and the `ReplaceOp` forms)
- Java: `TokenStreamRewriter.RewriteOperation.toString`, `ReplaceOp.toString` (`tokens.get(index)`, the token's `toString`)
- Ballerina: `runtime/Ballerina/tokenstream_rewriter.bal` `BaseRewriteOperation.toString`, `ReplaceOp.toString`
- Kind: language
- Change: Go formats the token with `%d`, which for a `*CommonToken` prints Go's struct dump with `%!d(...)` markers; that text can't be produced. The token is printed with its `toString()`, which is Java's text (`[@1,1:1='b',<2>,1:1]`).
- Reason: section 3.4 (formatting), K114
- Behaviour impact: the text of the rewriter's two panic messages; no descriptor uses the rewriter. Checked in D197's test.

### D196: rollback copies the program
- Go: `runtime/Go/antlr/v4/tokenstream_rewriter.go:296-301` `(*TokenStreamRewriter).Rollback` (`is[MinTokenIndex:instructionIndex]`)
- Java: `TokenStreamRewriter.rollback` (`is.subList(MIN_TOKEN_INDEX, instructionIndex)`)
- Ballerina: `runtime/Ballerina/tokenstream_rewriter.bal` `TokenStreamRewriter.'rollback`
- Kind: language
- Change: Go's re-slice is `slice(MinTokenIndex, instructionIndex)`, a copy (section 3.5). Go's re-slice may run past the length into the slice's capacity (100 at first), giving nil entries or operations rolled back earlier; `slice` panics there, as Java's `subList` throws. Go has no observable aliasing otherwise: `AddToProgram` stores the slice it appends to (K116).
- Reason: section 3.5 (sub-slices, `cap`), K116
- Behaviour impact: a rollback past the end of a program panics, as in Java, where Go returned a longer program; nothing calls it. Checked in D197's test.

### D197: tests/tokenstream_rewriter_test.bal
- Go: n/a
- Java: `runtime-testsuite/test/org/antlr/v4/test/runtime/java/api/TestTokenStreamRewriter.java` (expected texts)
- Ballerina: `runtime/Ballerina/tests/tokenstream_rewriter_test.bal`; `tests/e40_probe_test.bal` changed
- Kind: added
- Change: The 41 cases (of 43) of Java's `TestTokenStreamRewriter` whose input the lexer double of `tests/lexer_test.bal` can read (all but the two `x = 3 * 0;` cases), with Java's expected texts and messages (token types `<97>` to `<99>` where Java's lexer has 1 to 3); `getText` on intervals and named programs, `rollback`, `deleteProgram`, the last rewrite token index and the range error; K22's insert-after inside a replace, overlapping deletes, overlapping `""` replaces and nil insert texts (D194); and the texts Go keeps (K114's `DeleteOP` and the insert-after op's empty name, K117's insertion order). The E40 probe gains the four operation classes as `RewriteOperation`s, and checks that the three distinct ones pass only their own `is` test.
- Reason: D194 to D196 depart from Go
- Behaviour impact: none (not part of the built package)

### D198: no single viable alt for an empty list, and allSubsetsEqual compares values (K5, K118)
- Go: `runtime/Go/antlr/v4/prediction_mode.go:431-444` `PredictionModeallSubsetsEqual`, `:523-536` `PredictionModegetSingleViableAlt`
- Java: `runtime/Java/src/org/antlr/v4/runtime/atn/PredictionMode.java` `allSubsetsEqual`, `getSingleViableAlt`
- Ballerina: `runtime/Ballerina/prediction_mode.bal` `predictionModeallSubsetsEqual`, `predictionModegetSingleViableAlt`
- Kind: java-over-go
- Change: `predictionModegetSingleViableAlt` returns -1 for an empty list, as Java's `viableAlts.nextSetBit(0)` does, where Go returned `ATNInvalidAltNumber`. The rest of Go's loop is kept: it gives Java's result for every non-empty list of non-empty sets (K5), and an empty set's `minValue` is already Java's -1 (K36). `predictionModeallSubsetsEqual` compares each set with the first using `BitSet.'equals` (values), as Java's `next.equals(first)` does, where Go's `alts != first` compared pointers. The empty list still returns true, as in Go: Java's `it.next()` would throw, but the only caller tests `allSubsetsConflict` on a non-empty `reach` first.
- Reason: K5 (decided 2026-11-30), K118 (decided 2026-12-04)
- Behaviour impact: in `LL_EXACT_AMBIG_DETECTION` mode, full-context prediction stops and reports the ambiguity as soon as every subset conflicts and all of them are equal, as in Java; Go read on. This mode is used in 12 FullContextParsing and SemPredEvalParser descriptors (phase 4b). Checked in D200's test.

### D199: SLL's duplicate set without predicates has fullCtx true (K119)
- Go: `runtime/Go/antlr/v4/prediction_mode.go:168-200` (SLL block `:180-196`, `:186`) `PredictionModehasSLLConflictTerminatingPrediction` (`NewATNConfigSet(false)`)
- Java: `PredictionMode.java` `hasSLLConflictTerminatingPrediction` (`new ATNConfigSet()`, `ATNConfigSet.java:109`)
- Ballerina: `runtime/Ballerina/prediction_mode.bal` `predictionModehasSLLConflictTerminatingPrediction`
- Kind: java-over-go
- Change: The set that collects the configurations without their predicates is `newATNConfigSet(true)`, so `add` merges their contexts with `rootIsWildcard` false, as in Java (`EMPTY + x` is `[x, $]`). Go's `false` merged with the wildcard (`EMPTY + x` is `EMPTY`). The parameter `configs`, which Go reassigns, is `configs0` (section 2). Go's other set defaults (K71, K78) stay closed: those sets are never merged in a way that shows the flag.
- Reason: K119 (decided 2026-12-04)
- Behaviour impact: in SLL mode with predicates, a decision whose configurations differ only by predicate and context can keep going where Go stopped at a conflict, as in Java. No descriptor combines SLL with predicates. Checked in D200's test (Java: false; Go's set: true).

### D200: tests/prediction_mode_test.bal
- Go: n/a
- Java: `PredictionMode.java` (expected values from `experiments/ref/PredictionModeCheck.java`, local only)
- Ballerina: `runtime/Ballerina/tests/prediction_mode_test.bal`
- Kind: added
- Change: Checks of the mode constants; the rule-stop-state tests on mixed, all-stop and empty sets; the conflicting subsets (compared sorted, since their order is never used), the conflict tests, `GetAlts`, the unique and single viable alts, the state-to-alt map and `hasStateAssociatedWithOneAlt`; the SLL termination test with and without a predicate (K119); and `allSubsetsEqual` with two equal sets in separate objects (K118), and with an empty list for `getSingleViableAlt` (K5). The values come from Java's `PredictionMode` on the same sets. `prediction_mode.go` declares no classes, so the E40 probe is unchanged.
- Reason: D198 and D199 depart from Go
- Behaviour impact: none (not part of the built package)

### D201: BaseParser's embedded recognizer, optional fields and casts
- Go: `runtime/Go/antlr/v4/parser.go` `Parser`, `BaseParser`, `NewBaseParser` and every method
- Java: n/a
- Ballerina: `runtime/Ballerina/parser.bal`
- Kind: language
- Change: The embedded `*BaseRecognizer` is a public field `base` (Q2 constraint 5, as `BaseLexer.base`, D170), replaced in `newBaseParser` by `newBaseRecognizer()`, with one-line delegations of the promoted methods; Go's reads of promoted fields (`p.state`, `p.LiteralNames`, `p.GrammarFileName`) go through `base`. `Interpreter` is a public field `interpreter` of the class `ParserATNSimulator?`, and `getInterpreter` returns the object type `IATNSimulator?` (section 3.5, E40, D139); Go's `p.Interpreter.atn` and `.decisionToDFA` read `base.atn` and `base.decisionToDFA_` of the simulator, cast with `<ParserATNSimulator>` and `<ATN>`, which panic where Go would dereference nil. The fields holding Go interfaces or pointers are optional with nil defaults (`input`, `errHandler`, `ctx`, `tracer`, `parseListeners`), and so are the results Go may return as nil (`getTokenStream`, `getInputStream`, `getCurrentToken`, `getParserRuleContext`, and `'match` and `matchWildcard`, which return nil on an error, Q3a); `getErrorHandler`, `getTokenFactory` and `consume` cast to non-optional results, as `BaseLexer.getTokenFactory` does. `buildParseTrees` defaults to Go's zero value, false; `newBaseParser` sets it to true. `Match` is quoted (`'match`). Blank parameters are `_p1`. `Pop`'s two ignored results are an `if ... is error` with an empty body, since an unused variable is a warning and `_` can't hold an error. Go's `append(s[0:idx], s[idx+1:]...)` in `RemoveParseListener` is `remove(idx)` on the same array, so the list `getParseListeners` returned shrinks too, as Java's `List.remove` does (Go's re-slice left the caller a stale length; section 3.5, splices). `NotifyErrorListeners`' nil token default uses section 3.5's `x0 is () ? d : x0`, and so does `GetRuleInvocationStack`'s nil context. `compileParseTreePattern` keeps Go's grouped parameter type, so all three parameters are `Lexer`. `GetDFAStrings` uses `goutil.bal`'s `sprint` (K121). `bypassAltsAtnCache` is a non-public module `map<int>`, unused as in Go. `DumpDFA` prints with `io:println` and `io:print`.
- Reason: section 3.2 (Pattern 1), section 3.5 (nil, E40, splices), section 2 (keywords, blank parameters), Q2 constraint 5, E7
- Behaviour impact: none

### D202: matchedEOF, matchWildcard's error check and parent walks that end at nil (K17, K3, K53)
- Go: `runtime/Go/antlr/v4/parser.go:106-119, 146-167, 185-199, 463-475` (K17, K3), `:534-553, 555-564, 582-610` (K53)
- Java: `runtime/Java/src/org/antlr/v4/runtime/Parser.java` `reset`, `match`, `matchWildcard`, `exitRule`, `unrollRecursionContexts`, `getInvokingContext`, `isExpectedToken`
- Ballerina: `runtime/Ballerina/parser.bal` `BaseParser.matchedEOF`, `reset`, `'match`, `matchWildcard`, `exitRule`, `unrollRecursionContexts`, `getInvokingContext`, `isExpectedToken`
- Kind: java-over-go
- Change: K17: a new field `matchedEOF`, set by `'match` when it matches `TokenEOF` and cleared by `reset`; `exitRule` sets the stop token to `LT(1)` (the EOF token) when it is set, else `LT(-1)`, as Java does. It is not cleared after the rule, as in Java. Java's `isMatchedEOF` getter is not added. K3: `matchWildcard` returns nil when `recoverInline` has set an error, as `'match` does, where Java's `recoverInline` throws; Go went on and used the nil token. K53: the walks up the context in `unrollRecursionContexts` (with parse listeners), `getInvokingContext` and `isExpectedToken` cast the parent with `<ParserRuleContext?>`, so a context without a parent ends the walk as Java's `(ParserRuleContext)p.parent` does; Go's type assertion on a nil interface panicked. The walks that test for a parent first (`exitRule`, `addContextToParseTree`, `enterOuterAlt`, `getRuleInvocationStack`) are unchanged.
- Reason: K17 (decided 2026-11-30), K3 (decided 2026-11-30, the `MatchWildcard` item), K53 (decided 2026-12-03; row 43's Watch note)
- Behaviour impact: a rule that ends in EOF has the EOF token as its stop token, as in Java, which every parser test that prints `$ctx.stop` or a tree's text sees (phase 4b); `getInvokingContext` returns nil for a rule not on the stack, and a left-recursive start rule with a parse listener unrolls to nil instead of panicking. Checked in D204's test.

### D203: Parser and ParserRuleContext declare some included methods again (E52, E56)
- Go: `runtime/Go/antlr/v4/parser.go:12-33` `Parser`; `parser_rule_context.go:12-31` `ParserRuleContext`
- Java: n/a
- Ballerina: `runtime/Ballerina/parser.bal` `Parser`; `runtime/Ballerina/parser_rule_context.bal` `ParserRuleContext`
- Kind: language
- Change: `Parser` declares again nine of `Recognizer`'s fifteen methods (`getLiteralNames`, `getSymbolicNames`, `getRuleNames`, `getState`, `setState`, `removeErrorListeners`, `hasError`, `getError`, `setError`), and `ParserRuleContext` fifteen of the eighteen methods of `RuleContext`, `RuleNode`, `ParseTree`, `SyntaxTree` and `Tree` (all but three; count corrected from 16/19 in review R-2b-6), so that other modules can call them through these types on a cached build (section 3.2, E52). They can't declare the others: `Parser`'s `sempred`, `precpred`, `action`, `addErrorListener`, `getErrorListenerDispatch` and `getATN`, and `ParserRuleContext`'s `toString`, `getRuleContext` and `toStringTree`. Declaring any of them again breaks the package's subtyping (E56, Parser side), so callers in other modules assign the value to `Recognizer`, `RuleContext`, `RuleNode` or `ParseTree` first. `ErrorStrategy` is checked with file 47. Reachability of all 9 + 15 redeclared methods through cached BIR was verified in `experiments/review_2b/parser_consumer/` (2026-12-04); safe redeclarations for `SyntaxTree`, `ParseTree`, `RuleNode`, `RuleContext`, `TerminalNode` and `ErrorNode` are in D225.
- Reason: section 3.2 (E52, E56)
- Behaviour impact: none in the runtime; phase 4b's tree-shape listener can call `getParent`, `getChild` and `getChildCount` on an `antlr:ParserRuleContext`

### D204: tests/parser_test.bal, TestParser, the E40 probe and the stubs for files 46 to 48
- Go: n/a
- Java: `Parser.java` (expected values from `experiments/ref/ParserCheck.java`, local only)
- Ballerina: `runtime/Ballerina/tests/parser_test.bal`; `tests/error_listener_test.bal` `TestParser`; `tests/e40_probe_test.bal`; `stubs.bal`
- Kind: added
- Change: The test builds parsers as `newBaseParser` does, but with a double of the error strategy (`ParserTestStrategy`, since `newDefaultErrorStrategy` is a stub until file 47) and a `ParserATNSimulator` whose ATN is set directly (file 48). It checks, against Java's `Parser` on the same steps over a `ListTokenSource` with the lexer double's tokens: a tree built with `'match`, the rule entry and exit methods and `enterOuterAlt`, with K17's stop token after EOF and its reset by a new stream; the rule invocation stack and the invoking context (K53); parse listeners (event order, recovery mode and error nodes, a conjured token, removal and the shared list, the nil-listener panic); the recursion contexts with a listener and no parent (K53) and into a parent, with the precedence stack and `precpred`; the expected tokens, those within the rule and `isExpectedToken` on `experiments/ref/atn/DParser.g4`'s ATN, including a context with an invoking state and no parent (K53); `notifyErrorListeners` with and without a token, the error count and the token factory. It also checks Q3a's nil from `'match` and K3's from `matchWildcard` when recovery sets an error, and K120's source name (Go's). `TestParser` implements the whole `Parser` type, panicking in the methods the listener and exception tests don't reach. The E40 probe gains `BaseParser` as a `Parser` and a `Recognizer` (built with `new`). `stubs.bal` replaces the `Parser` stub with stubs for `ErrorStrategy` and `newDefaultErrorStrategy` (file 47), `ParserATNSimulator` (file 48) and `TraceListener` and `newTraceListener` (file 46). `ErrorStrategy`'s stub methods, including Go's unexported `reset`, are public until file 47 decides (Q2 constraint 4). No test reaches a stub: the one test that resets a parser with a simulator clears it first.
- Reason: D201 to D203
- Behaviour impact: none (tests and stubs)

### D205: DiagnosticErrorListener's embedded listener, casts and optional rule names
- Go: `runtime/Go/antlr/v4/diagnostic_error_listener.go` `DiagnosticErrorListener` and its methods
- Java: n/a
- Ballerina: `runtime/Ballerina/diagnostic_error_listener.bal`
- Kind: language
- Change: The embedded `*DefaultErrorListener` is a field `base`, initialised with `new` where Go's `new(DiagnosticErrorListener)` leaves it nil (as D131 for the console listener), and `syntaxError` delegates to it. `GetTokenStream()` and `dfa.atnStartState` are optional in the port (D201, D124), so they are cast with `<TokenStream>` and `<DecisionState>`, which panic where Go would dereference nil. `GetRuleNames()` returns `string[]?`: a nil list has length 0, as Go's `len` gives. The blank parameters are `_p1` and `_p2`. The constructor comes after the class, as in `error_listener.bal`.
- Reason: section 3.2 (Pattern 1), section 3.5 (nil, nil slices), section 2 (blank parameters)
- Behaviour impact: none

### D206: tests/diagnostic_error_listener_test.bal and the E40 probe
- Go: n/a
- Java: `DiagnosticErrorListener.java` (expected values from `experiments/ref/DiagnosticCheck.java`, local only)
- Ballerina: `runtime/Ballerina/tests/diagnostic_error_listener_test.bal`; `tests/e40_probe_test.bal`
- Kind: added
- Change: On `experiments/ref/atn/DParser.g4`'s ATN, with D204's parsers, checks the three report messages against Java's: with and without `exactOnly` on an inexact ambiguity, with the reported alternatives and with alternatives taken from the configurations, the rule name in the decision description, a rule index past the rule names and an empty rule name, the input text, and the offending token (the current token, Java's one-argument `notifyErrorListeners`); and that `syntaxError` reports nothing. The E40 probe gains the listener as an `ErrorListener` (review R-38to40, judgment call d).
- Reason: D205
- Behaviour impact: none (tests)

### D207: TreesGetNodeText's alternative number and rule nodes without rule names (K24, K28)
- Go: `runtime/Go/antlr/v4/trees.go:46-53` (K24), `:63-69` (K28) `TreesGetNodeText`
- Java: `runtime/Java/src/org/antlr/v4/runtime/tree/Trees.java` `getNodeText(Tree, List<String>)`
- Ballerina: `runtime/Ballerina/trees.bal` `treesGetNodeText`
- Kind: java-over-go
- Change: K24: the alternative number is read from the node itself (`(<RuleContext>t).getAltNumber()`), as Java's `((RuleContext) t).getAltNumber()`, where Go read it from `GetRuleContext()`'s result; the rule index still comes from `getRuleContext()`, as in both. K28: when the payload is a rule context, the text is `toString((), ())`, Java's `RuleContext.toString()`, which prints the invoking states (`[7 5]`); Go's `fmt.Sprint` dumped the struct. Other payloads keep Go's `fmt.Sprint`, through `goutil.bal`'s `sprint`.
- Reason: K24 (decided 2026-11-30), K28 (decided 2026-12-04)
- Behaviour impact: K24 only for a context that overrides `getAltNumber` but not `getRuleContext`; K28 only for a tree printed without rule names or a recognizer, which no descriptor does. Checked in D208.

### D208: tests/trees_test.bal and DerivedContext's alternative number
- Go: n/a
- Java: `tree/Trees.java` (expected values from `experiments/ref/TreesCheck.java`, local only)
- Ballerina: `runtime/Ballerina/tests/trees_test.bal`; `tests/parser_rule_context_test.bal` `DerivedContext`
- Kind: added
- Change: On a tree with terminal and error nodes, a token text with whitespace, an EOF node and a middle context that embeds `BaseParserRuleContext` with an alternative number of 3 (K24), checks against Java's `Trees`: `treesStringTree` and `toStringTree` with rule names, `treesStringTree` and `treesGetNodeText` without (K28), the node texts, children, ancestors (of a leaf and of the root), `findAll` for tokens and rules, and descendants. `DerivedContext` gains a field `altOverride` that `getAltNumber` returns when it isn't 0, so the earlier tests, which leave it 0, are unchanged.
- Reason: D207
- Behaviour impact: none (tests)

### D209: trees.go's string building, casts and slice pointer
- Go: `runtime/Go/antlr/v4/trees.go` `TreesStringTree`, `TreesGetNodeText`, `TreesGetChildren`, `TreesgetAncestors`, `treesFindAllNodes`, `TreesDescendants`
- Java: n/a
- Ballerina: `runtime/Ballerina/trees.bal`
- Kind: language
- Change: `TreesStringTree`'s `res +=` in the loop pushes onto a `string[]` joined at the end (section 3.4, never `+=` in a loop). `GetChild` returns `Tree?` in the port, so its results are cast with `<Tree>` or `<ParseTree>`, and `GetSymbol()` with `<Token>`, which panic where Go would dereference nil or fail its assertion. The type switch is an `if` chain; `t.(TerminalNode)` and `t.(ParserRuleContext)` with `ok` are `is` tests followed by casts. `*[]ParseTree` is `ParseTree[]` (section 3.5). `TreesgetAncestors` reassigns its parameter, so it is `t0` with a local `Tree? t` (section 2), cast once before the first `getParent`. The parameters `ruleNames` that Go reassigns are `ruleNames0` (section 2).
- Reason: sections 2, 3.4, 3.5
- Behaviour impact: none

### D210: TraceListener's parser field and casts
- Go: `runtime/Go/antlr/v4/trace_listener.go` `TraceListener`, `NewTraceListener`
- Java: n/a
- Ballerina: `runtime/Ballerina/trace_listener.bal`
- Kind: language
- Change: The `*BaseParser` field is a `BaseParser?` with a nil default (section 3.5); the methods cast it, and the parser's optional `getRuleNames()` result, `input`, `ctx` and `LT(1)` result (D201), which panic where Go would dereference nil. `fmt.Println` is `io:println`; `fmt.Sprint(node.GetSymbol())` is `goutil.bal`'s `sprint`, which calls the token's `toString`. The blank parameter is `_p1`. The constructor comes after the class.
- Reason: section 3.5 (nil), section 3.4 (formatting), section 2 (blank parameters)
- Behaviour impact: none

### D211: tests/trace_listener_test.bal and the E40 probe
- Go: n/a
- Java: `Parser.java` `TraceListener` (expected lines from `experiments/ref/TraceCheck.java`, local only)
- Ballerina: `runtime/Ballerina/tests/trace_listener_test.bal`; `tests/e40_probe_test.bal`
- Kind: added
- Change: With D204's parsers and `setTrace`, checks the lines printed on entering and leaving rules and on consuming tokens, that an error node prints nothing, and that `setTrace(())` removes the listener, against Java's `setTrace(true)` and `setTrace(false)`. The lines are captured through a `test:Mock` of `io:println` that passes calls through to the real function outside this test (as D133 does for `io:fprintln`). The E40 probe gains the listener as a `ParseTreeListener` (review R-38to40, judgment call d).
- Reason: D210
- Behaviour impact: none (tests)

### D212: DefaultErrorStrategy follows Java on K16, K8, K53 and K25
- Go: `runtime/Go/antlr/v4/error_strategy.go:26-30, 198-201` (K16, `Sync`), `:365` (K16, `RecoverInline`), `:465-470` (K8, `GetMissingSymbol`), `:611-625` (K53, `GetErrorRecoverySet`), `:105-108` (K25, `ReportError`)
- Java: `runtime/Java/src/org/antlr/v4/runtime/DefaultErrorStrategy.java` `sync`, `recoverInline`, `getMissingSymbol`, `getErrorRecoverySet`, `reportError`
- Ballerina: `runtime/Ballerina/error_strategy.bal` `DefaultErrorStrategy`
- Kind: java-over-go
- Change: K16: two new fields, `nextTokensContext` and `nextTokensState`. `sync` tests LA(1) first and, when the next tokens contain it, forgets them (state `ATNStateInvalidStateNumber`); when they contain epsilon, it saves the current context and state unless a context is already saved, and returns. Go returned on either test. `recoverInline`'s exception is `newInputMisMatchExceptionWithState(recognizer, nextTokensState, nextTokensContext)` (D138) when a context is saved, so it expects what follows that context. K8: the missing token's text is `<missing ` plus Java's `getVocabulary().getDisplayName(t)`, which `IntervalSet.elementName` gives (the literal name, then the symbolic name, then the number; K19); Go looked at the literal names only. K53: `GetErrorRecoverySet` walks up with `<ParserRuleContext?>`, so a context without a parent ends the walk as Java's `ctx.parent` does; Go's assertion panicked. K25: another kind of exception is announced on stderr, not stdout, with the class name that `(typeof e).toString()` gives without its `typedesc ` prefix (Q20), e.g. `antlr4:BaseRecognitionException`; Java prints its Java class name (`org.antlr.v4.runtime.RecognitionException`) and Go printed `reflect.TypeOf(e).Name()`. Go's statements are kept in comments.
- Reason: K16, K8, K25 (decided 2026-11-30), K53 (decided 2026-12-03), Q20
- Behaviour impact: K16 changes the expected tokens of a `mismatched input` message after a sync that reached epsilon, which parser descriptors with nullable subrules print (phase 4b); K8 changes `<missing X>` for tokens with only a symbolic name (`ParserErrors`); K53 and K25 reach no descriptor. Checked in D216 (K16, K8, K53 with file 48's tests; K25 now).

### D213: error_strategy.go's interface visibility, optional fields, casts and the embedded strategy
- Go: `runtime/Go/antlr/v4/error_strategy.go` `ErrorStrategy`, `DefaultErrorStrategy`, `BailErrorStrategy` and their methods
- Java: n/a
- Ballerina: `runtime/Ballerina/error_strategy.bal`
- Kind: language
- Change: `ErrorStrategy.reset` is public, as Java's is, where Go's is unexported: a class in another module can't include an object type with a non-public method (Q2 constraint 4), and the strategies are meant to be replaced by users (as `setTokenFactory` and the simulator's `reset`, D168, D169). The unexported helpers (`beginErrorCondition`, `endErrorCondition`, `escapeWSAndQuote`, `consumeUntil`) stay non-public. The `*IntervalSet` field is optional. `GetInterpreter().atn` is `(<IATNSimulator>recognizer.getInterpreter()).ATN()` cast with `<ATN>` (D139), and the optional results of `getInputStream`, `getTokenStream`, `getCurrentToken`, `getParserRuleContext`, `getRuleNames`, `getExpectedTokens`, `getTarget`, `followState` and the ATN's states are cast, which panic where Go would dereference nil. The type switch in `ReportError` is an `if` chain with Go's `default:` last (section 3.5); the switch in `Sync` is a `match`, and its `default:` an empty `_` arm. The exception classes' shadowed fields that Go reads (`e.offendingToken`) are the base exception's, through `getOffendingToken()`, since D137 left them out; `e.message` is `e.base.message`. Go's `expecting.addSet(...)` with an unused result is `_ = ...`, and `recognizer.Consume()` is `_ = recognizer.consume()`. `escapeWSAndQuote` reassigns its parameter (`s0`, section 2) and uses `goutil.bal`'s `replaceAll`. The embedded `*DefaultErrorStrategy` of `BailErrorStrategy` is a field `base`, replaced in `newBailErrorStrategy`, with a one-line delegation for every promoted method, unexported ones included. Blank parameters are `_p1`. The constructors come after their classes.
- Reason: section 3.2 (Pattern 1), section 3.5, section 2, Q2 constraint 4, D137, D139
- Behaviour impact: none

### D214: ParseCancellationException's cause and the ParseCancellationError sentinel (K3)
- Go: `runtime/Go/antlr/v4/error_strategy.go:689` `BailErrorStrategy.Recover` (`// TODO: we don't emit e properly`); `errors.go:237-259` `ParseCancellationException`
- Java: `runtime/Java/src/org/antlr/v4/runtime/BailErrorStrategy.java` `recover`, `recoverInline`; `misc/ParseCancellationException.java` `ParseCancellationException(Throwable cause)`
- Ballerina: `runtime/Ballerina/errors.bal` `ParseCancellationException.cause`, `getCause`, `newParseCancellationExceptionWithCause`, `ParseCancellationError`; `runtime/Ballerina/error_strategy.bal` `BailErrorStrategy.recover`
- Kind: added
- Change: `ParseCancellationException` gains a field `cause` and Java's `getCause()`, and a constructor `newParseCancellationExceptionWithCause(cause)`, Java's `ParseCancellationException(Throwable)`. `BailErrorStrategy.recover` sets the parser's error to an exception whose cause is the exception it gave up on, as Java throws `new ParseCancellationException(e)`; Go's had no cause. `recoverInline` gives `recover` the `InputMisMatchException`, so its cause is that exception, as in Java. The public `distinct` error type `ParseCancellationError` is the second sentinel of Q3a: generated rule functions return it to unwind past every rule, as Java's exception unwinds past their `catch (RecognitionException)`. An error can't hold the exception object (E3a), so the parser holds it (`getError()`) with its cause. How the rule functions produce and re-raise the sentinel (Go.stg's `errorExit`, `errorCheck`) is phase 3b's.
- Reason: K3 (decided 2026-11-30), Q3a, D140 (which left this for file 47)
- Behaviour impact: a bailing parse unwinds with its cause, as in Java, once phase 3b's templates use the sentinel; Go's bail path panicked (K3). Checked in D216.

### D215: the test parsers use newBaseParser; ParserTestStrategy delegates to a DefaultErrorStrategy
- Go: n/a
- Java: n/a
- Ballerina: `runtime/Ballerina/tests/parser_test.bal` `parserFor`, `ParserTestStrategy`; `tests/e40_probe_test.bal`
- Kind: added
- Change: With `newDefaultErrorStrategy` ported, `parserFor` and the E40 probe build parsers with `newBaseParser(())`, as row 43's note planned (D204), and set the double with `setErrorHandler`. The double implements the whole `ErrorStrategy`, delegating `recover`, `sync` and `reportError` to a `DefaultErrorStrategy`. The E40 probe gains `DefaultErrorStrategy` and `BailErrorStrategy` as `ErrorStrategy`s (review R-38to40, judgment call d). `ErrorStrategy` includes no other type, so E52/E56 redeclaration doesn't apply to it.
- Reason: D204, D213
- Behaviour impact: none (tests)

### D216: tests/error_strategy_test.bal
- Go: n/a
- Java: `DefaultErrorStrategy.java`, `BailErrorStrategy.java` (expected values from `experiments/ref/ErrorStrategyCheck.java`, local only; state numbers from `experiments/ref/AtnDump.java`)
- Ballerina: `runtime/Ballerina/tests/error_strategy_test.bal`
- Kind: added
- Change: On `experiments/ref/atn/DParser.g4`'s ATN, with tokens from the lexer double whose types and texts are mapped from their characters, and the grammar's literal and symbolic names, checks against Java: `reportError` for a no-viable-alternative (with an EOF start token), a mismatched input and another exception (K25, Q20, through D133's `io:fprintln` mock), with the recovery mode suppressing a second report; `recoverInline` by single-token deletion; `getMissingSymbol` at EOF with the lookback token, and for a set; the bail strategy's `recover` and `recoverInline` (K3's cause, and the exception on every context), its empty `sync` and its reports; and `getTokenErrorDisplay` (K124). The paths that read the ATN through the simulator's `ATN()` (`sync` at a block start, at a loop back and in recovery mode, K16's saved context and its clearing, single-token insertion with a literal name and K8's symbolic one, `recover` with its one-token failsafe, the recovery set with K53, a failed predicate) were checked against Java with the stub's `ATN()` returning the ATN for one run, not committed; those tests are added with file 48, whose stub panics there (section 5, step 6).
- Reason: D212 to D214
- Behaviour impact: none (tests)

### D217: closure follows Java's recursion (K125)
- Go: `runtime/Go/antlr/v4/parser_atn_simulator.go:992` `closure`, `:996-1060` `closureCheckingStopState`, `:1063-1110` `closureCheckingStopStateRecursive` (its call at `:1095`), `:1177` `closureWork`
- Java: `runtime/Java/src/org/antlr/v4/runtime/atn/ParserATNSimulator.java:1440-1501` `closureCheckingStopState`
- Ballerina: `runtime/Ballerina/parser_atn_simulator.bal` `closure`, `closureCheckingStopState`, `closureCheckingStopStateRecursive`, `closureWork`
- Kind: java-over-go
- Change: `closure`, `closureWork` and `closureCheckingStopStateRecursive` call `closureCheckingStopStateRecursive`, Go's port of Java's algorithm, which passes `depth - 1` on a rule return and visits the return states in order; Go's three call sites call the iterative `closureCheckingStopState`. The iterative function is ported as written and nothing calls it. Its `visited` map is keyed by `*ATNConfig`, an identity set; `ATNConfig` has no id (section 3.5's identity-map row), so it is a list tested with `===`, which is linear per lookup, but it is never called.
- Reason: K125 (decided 2026-12-04, option (a)); E58 for the recursion depth
- Behaviour impact: a context-dependent predicate after a call to another rule in the same decision is collected in prediction, as in Java (Go ignored it); configurations reached through rule returns are added in Java's order. Checked in D222 (`parserATNSimulatorFollowsJavaOnK125`). Deep recursion overflows Ballerina's default thread stack sooner than Java's (E58: 755 levels of a two-method recursion); BallerinaRunner can pass `-Xss16m` if a descriptor needs it.

### D218: the parser simulator's locks (lock decision)
- Go: `runtime/Go/antlr/v4/parser_atn_simulator.go:91-178` `AdaptivePredict` (`atn.stateMu`, `atn.edgeMu`), `:324-336` `getExistingTargetState` (`atn.edgeMu`), `:1555-1584` `addDFAEdge` (`atn.stateMu`, `atn.edgeMu`), `:1595-1624` `addDFAState`
- Java: `ParserATNSimulator.java` `adaptivePredict` (no lock), `getExistingTargetState` (no lock), `addDFAEdge` (`synchronized (from)`), `addDFAState` (`synchronized (dfa.states)`)
- Ballerina: `runtime/Ballerina/parser_atn_simulator.bal` `adaptivePredict`, `getExistingTargetState`, `addDFAEdge`, `addDFAState`; `runtime/Ballerina/dfa.bal` `DFA.addParserDFAState`
- Kind: java-over-go
- Change: Go's per-ATN `stateMu` and `edgeMu` are not ported. As the lock decision says, the regions Java guards are locked methods of the object Java locks: `addDFAState`'s lookup, numbering, `optimizeConfigs` and `Put` are the new `DFA.addParserDFAState`, which returns the stored state and whether it was there (the two trace lines are printed by the caller, after it); `addDFAEdge`'s edge write is `from.setEdgeLocked(t + 1, to, maxTokenType + 1 + 1)`, which allocates the edges only when there are none, as Go's `if from.getEdges() == nil`. `getExistingTargetState` reads through `previousD.getEdgeLocked(t + 1)`, which returns nil for no edges or an index past the end, Go's two tests; Java takes no lock there, Go its `edgeMu` read lock. `adaptivePredict` reads and writes a regular DFA's `s0` with `getS0Locked` and `setS0Locked` (as the lexer, D188; `setS0Locked` added in review R-2b-3) and reads a precedence DFA's start state without a lock, as Java does; `setPrecedenceStartState` locks `s0` (D190). Like `addLexerDFAState`, `addParserDFAState` reaches module variables through `get`, `put` and `optimizeConfigs`, so it locks those (E57): one lock for every DFA, coarser than Java's.
- Reason: lock decision (PORTING.md section 8, 2026-12-04), section 3.6, E55, E57; PORT_ORDER row 48's watch note
- Behaviour impact: none single-threaded. Two parser simulators adding to one DFA lose no state, and `setPrecedenceStartState` and `addDFAEdge` on one state lose no write (D222's lock tests; with `addParserDFAState`'s `lock` removed, 477 of 60000 states were lost).

### D219: getTokenName gives Java's display name (K25)
- Go: `runtime/Go/antlr/v4/parser_atn_simulator.go:1466-1480` `GetTokenName`
- Java: `ParserATNSimulator.java` `getTokenName`, `VocabularyImpl.getDisplayName`
- Ballerina: `runtime/Ballerina/parser_atn_simulator.bal` `getTokenName`
- Kind: java-over-go
- Change: `getTokenName(t)` gives `EOF` for EOF, else Java's display name (the literal name if not empty, else the symbolic name if not empty, else the number; `""` stands for Java's null, as in the generated names, section 3.8), followed by `<t>` unless the display name is the number. Go printed the literal name with `<t>` when there was one, even `""`, and its symbolic-name branch tested the literal names' length. Go's code is kept in a comment.
- Reason: K25
- Behaviour impact: debug output and `NoViableAlt` diagnostics through the simulator print Java's names. Checked against Java in D222.

### D220: TURN_OFF_LR_LOOP_ENTRY_BRANCH_OPT (K35)
- Go: `runtime/Go/antlr/v4/configuration.go:17` `runtimeConfig` (`lRLoopEntryBranchOpt: true`); `parser_atn_simulator.go:1183-1184` `canDropLoopEntryEdgeInLeftRecursiveRule`
- Java: `ParserATNSimulator.java` `TURN_OFF_LR_LOOP_ENTRY_BRANCH_OPT`, `getSafeEnv`
- Ballerina: `runtime/Ballerina/configuration.bal` `runtimeConfigLiteral` (imports `ballerina/os`)
- Kind: java-over-go
- Change: The module variable `runtimeConfig` is initialized with `lRLoopEntryBranchOpt` off when the environment variable `TURN_OFF_LR_LOOP_ENTRY_BRANCH_OPT` is `true` in any case (Java's `Boolean.parseBoolean`), read once, as Java reads it once into a static final; otherwise on, as in Go. `WithLRLoopEntryBranchOpt` still overrides it. `canDropLoopEntryEdgeInLeftRecursiveRule` is Go's, testing the field.
- Reason: K35 (decided in the phase 2b prompt, option (a))
- Behaviour impact: the variable turns the optimization off, as in Java; no descriptor sets it.

### D221: parser_atn_simulator.go's shape
- Go: `runtime/Go/antlr/v4/parser_atn_simulator.go`
- Java: `ParserATNSimulator.java`
- Ballerina: `runtime/Ballerina/parser_atn_simulator.bal`
- Kind: language
- Change: The embedded `BaseATNSimulator` is a field `base` (section 3.2), with one-line delegations for `IATNSimulator`'s three methods and `getCachedContext`; `newParserATNSimulator` builds it and comes after the class, as do `ATNConfigSetPair` (Go declares it between two methods) and the constructor's comments. Public: `reset` (matching Java and Q2 constraint 4, as D169), plus Go's exported methods (`adaptivePredict`, `getPredictionMode`, `setPredictionMode`, `getTokenName`, and — `protected` in Java, exported in Go — `getAltThatFinishedDecisionEntryRule`, the three reports, and `ClosureBusy.put`); the rest stays unexported. `execATN` and `execATNWithFullContext` return the tuple `[int, RecognitionException?]` (section 3.3). `AdaptivePredict`'s deferred cleanup (clearing `dfa` and `mergeCache`, `seek`, `release`) runs before its single `return`, the only exit (section 3.3, Go `defer`). Nil-replacing locals use section 3.5's form (`D`, `outerContext`), and the parameter `to` that `addDFAEdge` reassigns is `to0` (section 2); `from` is quoted. `computeReachSet`'s `reach` and `execATNWithFullContext`'s are narrowed through locals (E22). `getPredsForAmbigAlts` sets a separate optional local to nil where Go sets `altToPred` to nil. `applyPrecedenceFilter`'s `map[int]*PredictionContext` is keyed by the state number's text (section 3.5). `getRuleName`'s `sb.Grow(32)` has no equivalent and is a comment. `dumpDeadEndConfigs` panics with Go's message and keeps Go's comment (K127). `ClosureBusy.put` casts the store's `any` result (Q4). Optional fields and results are cast where Go dereferences them, which panics where Go would. `<= nalts` loops use `while` (section 3.7). `dfa.s0.configs = ...` goes through a local, since a cast can't be assigned to. `ParserATNSimulator` includes only `IATNSimulator`, which includes no type, so E52/E56 redeclaration doesn't apply; the file sorts after `dfa_state.bal` and `atn_simulator.bal` (E46, E50), and the class is in the E40 probe.
- Reason: sections 2, 3.2, 3.3, 3.5, 3.7; Q2 constraint 4; E22, E44
- Behaviour impact: none

### D222: tests of file 48
- Go: n/a
- Java: `ParserATNSimulator.java`, `DefaultErrorStrategy.java` (expected values from `experiments/ref/atn/p48/P48Check.java` and `experiments/ref/ErrorStrategyCheck.java`, local only)
- Ballerina: `runtime/Ballerina/tests/parser_atn_simulator_test.bal`, `tests/error_strategy_atn_test.bal`, `tests/lock_test.bal`, `tests/e40_probe_test.bal`
- Kind: added
- Change: `parser_atn_simulator_test.bal` runs `adaptivePredict` on the ATN of `experiments/ref/atn/P48.g4` with hand-built contexts and compares the alt or the stored `NoViableAltException`, the input's index, the error listener's reports and the DFA's text with Java's: SLL failing over to full LL with a context sensitivity, on a DFA shared by three parsers; an ambiguity in LL, LL with exact ambiguity detection (K118) and SLL; K125's case (D217); left recursion with a precedence DFA and precedence predicates; LL(2) with no viable alternative (Q3a); and `getTokenName` (D219). Java prints `SemanticContext.Empty` as an object hash in one DFA text, where the port prints `{-1:-1}?` as Go does; that one predicate is compared with Go's text. The lexer double makes `+` a `more()`, so the test writes `+` as `P`. `error_strategy_atn_test.bal` holds D216's six tests of the strategy paths through the simulator's `ATN()`, checked against Java at file 47 and set aside until the stub was replaced; they pass unchanged. `lock_test.bal` gains the parser versions of the two lock tests (D218). The E40 probe gains `ParserATNSimulator` as an `IATNSimulator` (review R-31to32, judgment call a). 134 tests pass.
- Reason: D216, D217 to D219
- Behaviour impact: none (tests)

### D223: execATNWithFullContext builds NoViableAltException before rewinding input (K128)
- Go: `runtime/Go/antlr/v4/parser_atn_simulator.go:444-450` `execATNWithFullContext`
- Java: `runtime/Java/src/org/antlr/v4/runtime/atn/ParserATNSimulator.java:653-659` `execATNWithFullContext`
- Ballerina: `runtime/Ballerina/parser_atn_simulator.bal` `ParserATNSimulator.execATNWithFullContext`; `runtime/Ballerina/tests/parser_atn_simulator_test.bal` `parserATNSimulatorFollowsJavaOnK128`
- Kind: java-over-go
- Change: Constructs `NoViableAltException e = self.noViableAlt(input, outerContext, previous, startIndex);` **before** calling `input.seek(startIndex);`, and returns `[alt, e]` when `alt == ATNInvalidAltNumber`, matching Java (and `execATN`). Go sought back to `startIndex` first.
- Reason: K128 (review R-2b-1, decided 2026-12-04)
- Behaviour impact: full-context `NoViableAltException` past LL(1) now records the failure-position offending token and reports Java's exact `line L:C` and `no viable alternative at input '...'` text. Checked in `parserATNSimulatorFollowsJavaOnK128`.

### D224: closureCheckingStopStateRecursive propagates precedenceFilterSuppressed (K129)
- Go: `runtime/Go/antlr/v4/parser_atn_simulator.go:1037-1041, 1090-1094` `closureCheckingStopState`, `closureCheckingStopStateRecursive`
- Java: `runtime/Java/src/org/antlr/v4/runtime/atn/ParserATNSimulator.java:1477-1480` `closureCheckingStopState`
- Ballerina: `runtime/Ballerina/parser_atn_simulator.bal` `ParserATNSimulator.closureCheckingStopStateRecursive`, `closureCheckingStopState`; `runtime/Ballerina/tests/parser_atn_simulator_test.bal` `parserATNSimulatorFollowsJavaOnK129`
- Kind: java-over-go
- Change: Adds `c.setPrecedenceFilterSuppressed(config.getPrecedenceFilterSuppressed());` right after `c.setReachesIntoOuterContext(...)` when popping a return state out of a `RuleStopState` (and in the unused iterative copy for consistency), matching Java's packed `reachesIntoOuterContext` assignment.
- Reason: K129 (review R-2b-2, decided 2026-12-04)
- Behaviour impact: configurations in a precedence DFA that fall off the LR rule stop state and return through another rule keep `precedenceFilterSuppressed = true` through `applyPrecedenceFilter`. Checked in `parserATNSimulatorFollowsJavaOnK129`.

### D225: tree and RuleContext object types redeclare safe included methods (E52, E56)
- Go: `runtime/Go/antlr/v4/tree.go:20-52` `SyntaxTree`, `ParseTree`, `RuleNode`, `TerminalNode`, `ErrorNode`; `rule_context.go:26-40` `RuleContext`
- Java: n/a
- Ballerina: `runtime/Ballerina/tree.bal`, `runtime/Ballerina/rule_context.bal`
- Kind: language
- Change: Redeclares safe included methods on `SyntaxTree` (6 `Tree` methods), `ParseTree` (7 `SyntaxTree`+`Tree` methods), `RuleNode` (9 methods, omitting `toStringTree`), `TerminalNode` (9 methods, omitting `toStringTree`), `ErrorNode` (10 methods including `getSymbol`, omitting `toStringTree`), and `RuleContext` (9 methods, omitting `getRuleContext` and `toStringTree`), so cross-module callers can invoke `getText`, `getParent`, `getChildCount`, `getSourceInterval`, `getSymbol`, etc. directly on cached BIR builds without E56 subtyping failures.
- Reason: E52, E56, PORTING.md section 3.2, review R-2b-8 (judgment call e, 2026-12-04)
- Behaviour impact: none in the runtime; phase 3b/4b generated parsers and listeners call tree/context methods directly on cached builds without parent-type casts (except `toStringTree` and `getRuleContext`). Verified in `experiments/review_2b/parser_consumer/`.

### D226: BaseParser.reset and ErrorNode.errorNode are public (Q2 constraint 4)
- Go: `runtime/Go/antlr/v4/parser.go:106` `(*BaseParser).reset`; `tree.go:48, 223` `ErrorNode.errorNode`, `ErrorNodeImpl.errorNode`
- Java: `runtime/Java/src/org/antlr/v4/runtime/Parser.java:164` `public void reset()`
- Ballerina: `runtime/Ballerina/parser.bal` `BaseParser.reset`; `runtime/Ballerina/tree.bal` `ErrorNode.errorNode`, `ErrorNodeImpl.errorNode`
- Kind: language
- Change: Marks `BaseParser.reset()` `public` (matching Java's `public void reset()`, as `ErrorStrategy.reset` and the simulators' `reset` are) and marks `ErrorNode.errorNode()` and `ErrorNodeImpl.errorNode()` `public` so external classes can include `*antlr:ErrorNode` without failing Ballerina's cross-module type-reference rule (Q2 constraint 4).
- Reason: Q2 constraint 4, review R-2b-8 (judgment call f, 2026-12-04)
- Behaviour impact: none in the runtime; removes two cross-module visibility errors (`experiments/review_2b/vis_probe/`).
