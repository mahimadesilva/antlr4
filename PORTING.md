# Porting the Go runtime to Ballerina

Rules for mechanically porting the Go runtime to Ballerina, with Java as the semantic source of truth.

Status: draft rules, revised after four external reviews (PORTING_REVIEW.md, PORTING_REVIEW_2.md, PORTING_REVIEW_3.md, PORTING_REVIEW_4.md). Most open questions were decided on 2026-11-30 (section 8). Items still marked **OPEN** need a decision before the code they affect is ported.

Contents:
1. Evidence: Ballerina 2201.14.2 experiments (E1 to E45)
2. Naming map
3. Construct map
4. Toolchain and runner facts
5. Procedure for porting one file
6. Recording a deviation
7. When Java and Go disagree
8. Open questions
9. Deviation log
10. Disagreement log

---

## 1. Evidence: experiments

These programs were run on Ballerina 2201.14.2 (Swan Lake Update 14, language spec 2024R1) on Windows 11, 2026-11-29 and 2026-11-30. E10 to E21 were added to check the first review's claims, and E22 to E30 to check the second review's. The source files are kept in `runtime/Ballerina/experiments/`, which is local only (excluded through `.git/info/exclude`). Its README maps each file to its experiment ID and gives the run commands. Each rule below cites the experiment that justifies it. A rule with no citation is a convention, not a measured fact.

| ID | Question | Result |
|----|----------|--------|
| E1 | int overflow, shifts, Java 32-bit wrap-around | `int` is signed 64-bit. Binary `+`, `-`, `*` and `MIN/-1` **panic** on overflow (`{ballerina}NumberOverflow`), and `/0` panics. Unary minus is the exception (E17). `<<` never panics: high bits are dropped and the shift count is masked to 6 bits (`1 << 64 == 1`). `>>` is arithmetic and `>>>` is logical, both on 64 bits. `/` truncates and `%` takes the dividend's sign, as in Java and Go. `<int:Signed32>x` panics when x is out of range (it is a check, not a wrap). The helpers `toInt32`, `mul32`, `add32`, `shl32`, `ushr32` and `shr32` reproduced Java `MurmurHash` exactly on 7 inputs, including `Integer.MIN_VALUE`/`MAX_VALUE`. `shr32` as tested assumes its input is already a signed 32-bit value (section 3.1 hardens it). 10M `murmurUpdate` calls took 0.24 s. |
| E1 (Go) | Go's hash vs Java's | Go `murmurUpdate`/`murmurFinish` return `int(uint32)`, so hashes are never negative: Java's -68075478 is Go's 4226891818. Same low 32 bits, different value. |
| E2a | Does `*SomeClass` inclusion bring method bodies? | No: `no implementation found for the method 'getState'`. |
| E2b | Does it bring field defaults? | No: `uninitialized field 'state'`. Only the field declarations are copied. |
| E2c | Including a class with `private` members | Compile error: `invalid object type inclusion with an object that has private fields or methods`. |
| E2d | Ways to reuse an implementation | All three ran and gave the same output: (1) composition plus one-line delegation methods, with a `virt` back-pointer to the most-derived object; (2) object-type inclusion for the declarations, with bodies in module-level functions that take the object type; (3) class inclusion, which still needs every body rewritten. **Diamond inclusion is rejected** (`redeclared symbol 'describe'`): a class can't include two types that share a parent. For non-`distinct` types, structural typing makes a class a member of any object type whose members it has, so such diamonds can be flattened without losing assignability. For `distinct` types this doesn't work (E11). |
| E2e | Structural vs nominal type tests | Plain object types are structural: a `TerminalNode` class passed `is ErrorNode` when ErrorNode added no members. With `distinct` object types, `is` is nominal (false for the terminal class, true for the error class, which is also a TerminalNode). A failed cast `<T>x` panics. |
| E3a | Can an error carry mutable objects (recognizer, ctx, token)? | No: `invalid error detail type ..., expected a subtype of 'map<ballerina/lang.value:0.0.0:Cloneable>'`. An error's detail can hold only immutable or cloneable data. |
| E3b | Exceptions, panic/recover, Go's `SetError` + `goto errorExit` | (1) `distinct` error types form a hierarchy, and `e is RecognitionException` holds for an `InputMismatchException`. (2) `check` inside `do { } on fail T e { }` jumps to the `on fail` block from inside nested loops, even when the function's return type has no error. **It is not a selective catch** (E10). (3) Rethrowing with a cause works: `error ParseCancellationException("bail", e)`. (4) The Go pattern works: the exception object is stored on the recognizer, `check p.errorCheck()` returns a sentinel error, and `on fail` acts as `errorExit:`. (5) `trap f()` catches a `panic` from 6 frames down, but **it also catches runtime panics** such as IndexOutOfRange. **`on fail` does not catch panics.** (6) Costs: 100k error values 0.49 s, 100k plain objects 0.13 s, 100k panic+trap at depth 20 0.61 s. |
| E4 | Strings | Ballerina strings are sequences of code points. `"a\u{1F600}b".length()` is 3 (Java 4, Go `len` 6 bytes / 3 runes). Indexing, `substring` and `getCodePoint(i)` use code-point indexes, like Go `[]rune` (`getCodePointAt` does not exist). `s[i]` is a `string:Char`. `string:fromCodePointInt` **returns an error** for surrogates (0xD800 to 0xDFFF), values above 0x10FFFF and -1. **Correction (E32):** it checks only the low 32 bits, so some values outside the 32-bit range pass as valid. Escapes: see E15. Comparison is by code point, so `"\u{FFFF}" < "\u{10000}"` is true, while Java's UTF-16 `compareTo` says the reverse. There is no normalization. 200k `+=` appends took 3.8 s, while push to `string[]` and `string:'join` took 0.23 s. Indexing a 400k non-BMP string costs about the same with `getCodePoint` (0.08 s) as with `toCodePointInts` and `int[]` (0.085 s). **Correction (E37):** that string held one non-BMP character; with many, `getCodePoint` is quadratic. `io:fileReadString` reads UTF-8 correctly (E8). |
| E4 (stdout) | Output encoding (Windows) | With stdout redirected on Windows, the JVM encodes output in the ANSI code page (cp1252). `é` came out as the single byte `0xE9` and `😀`, which cp1252 can't represent, as `?` (`0x3F`). Both are wrong for a UTF-8 reader. `-Dstdout.encoding=UTF-8` fixes it, both with `java -jar` and through `JAVA_TOOL_OPTIONS` with `bal run`. The test infra decodes stdout as UTF-8 (`StreamReader.java:21`). On Linux and macOS, JDK 18+ already defaults to UTF-8; the flag is harmless there. |
| E5a | `?.` on objects, `==` on objects, objects as keys | All are compile errors: `type 'Tok?' does not support optional field access`, `operator '==' not defined for 'Tok' and 'Tok'`, map keys must be `string`, and table key fields must be a subtype of `anydata`. |
| E5b | Nil, interfaces, generics, custom-equality hash sets | `T?` with `x is ()` narrowing works, and so does `?:`. Object types are structural (a class that never names `Hashable` still satisfies it). A method can't be called on a union of classes (`undefined function 'put' in type '(JStoreMap\|JStoreTable)'`, e5c), so a shared object type is needed. A Go-style hash store (hash to bucket of items, `equals` within the bucket) works with either `map<Hashable[]>` keyed by `hash.toString()` or `table<record {readonly int hash; ...}> key(hash)`. The **map was faster**: 1.19 s vs 1.80 s for 200k puts and 200k gets. Identity maps need an explicit id per object, because Ballerina has no identity hash. Arrays are reference values: `slice` copies (Go slices alias), `push` through an alias mutates the original, an out-of-range read panics, and writing past the end of an `int[]` fills the gap with 0s. Arrays whose element type has no filler value behave differently (E16). |
| E6a | Isolation rules | An `isolated` function can't read a non-isolated module variable. An isolated object's mutable fields can only be accessed inside `lock`. See also E14. |
| E6b | Concurrency | A single `lock` may access **at most one** isolated module variable (`cannot access more than one variable for which usage is restricted in a 'lock' statement`, e6c), so related statics must share one record. With **isolated** functions, 4 strands from `start` ran in parallel: split-lock read-modify-write gave 173000/400000. Lazy init under `lock` ran exactly once with 8 workers (the `sync.Once` equivalent). A `final` module-level initializer runs once, before `main`. **Correction:** this experiment's non-isolated case (400000/400000) proved nothing, because `runtime:sleep(0)` doesn't yield. See E20 for the corrected result. |
| E7 | Reserved words among Go runtime names | Probed after lower-casing the first letter. Reserved Go method names: `String` (47 declarations: 40 methods and 4 interface declarations with no arguments, plus 3 that take arguments: `dfa.go:161`, `parser_rule_context.go:324`, `rule_context.go:39`; the probe's error scraper missed it, and E13 confirms it), `Equals` (18 methods, plus 2 unexported `equals` at `lexer_action.go:443` and `utils.go:143`), `Match` (2), `Type` (`PredictionContext.Type`), `Rollback` (`TokenStreamRewriter.Rollback`), `Lock` (4, in mutex.go and mutex_nomutex.go). Reserved Go field names: `start` (`Interval.Start`, `BaseParserRuleContext.start`, `BaseToken.start`, `RangeTransition.start`), `source` (`BaseToken.source`, `JStatRec.Source`), `lock` (`VisitList.lock`). Other reserved words likely as Go locals or parameters: `type`, `error`, `string`, `map`, `table`, `stream`, `check`, `fail`, `from`, `select`, `where`, `order`, `limit`, `join`, `on`, `in`, `is`, `new`, `let`, `var`, `final`, `int`, `float`, `byte`, `boolean`, `decimal`, `any`, `never`, `readonly`, `distinct`, `function`, `object`, `record`, `field`, `parameter`, `annotation`, `source`, `start`, `wait`, `worker`, `fork`, `flush`, `trap`, `panic`, `foreach`, `while`, `continue`, `break`, `return`, `const`, `do`, `enum`, `import`, `as`, `xml`, `json`, `future`, `typedesc`, `typeof`, `external`, `client`, `service`, `resource`, `remote`, `listener`, `configurable`, `transaction`, `retry`, `commit`, `conflict`, `outer`, `by`, `ascending`, `descending`, `isolated`, `xmlns`, and `_` (E13). The quoted form `'start` compiles (E9). This list is not exhaustive: always trust the compiler. |
| E7 (collisions) | Name collisions after mapping | One method pair collides: `BaseParserRuleContext.GetChild(i)` and `getChild(ctxType, i)`. One variable/function pair collides: `var defaultATNDeserializationOptions` (`atn_deserialization_options.go:9`) and `func DefaultATNDeserializationOptions` (line 51). A field and a method may not share a name (`redeclared symbol 'T.channel'`). After mapping, 8 Go field/method pairs clash: `ATNDeserializationOptions.{generateRuleBypassTransitions, readOnly, verifyATN}`, `BaseATNSimulator.{decisionToDFA, sharedContextCache}`, `CommonTokenStream.index`, `InputStream.{index, size}`. `index_` and `_index` are both legal field names (E9). |
| E8 | Replacement for `reflect.Type` / `Class<T>` | `value:ensureType(x, td)` with a `typedesc<RuleContext>` parameter filtered children by type correctly (2 of 3 for `ExprContext`, 3 of 3 for `RuleContext`). It is a subtype test, not an exact-type test (E21). The same program checks that `io:fileReadString` reads a UTF-8 file (`e8_input.txt`) correctly. |
| E9 | Names and `lock` in a plain (non-isolated) class | `index_` and `_index` are legal field names, and the quoted name `'start` compiles. `lock` in a non-isolated class compiles and runs. |
| E10 | Is `on fail T e` a selective catch? | No. `do { check failB(); } on fail ErrA e {}` with `failB() returns error?` fails to compile: `incompatible types: expected 'error', found 'ErrA'`. `T` must cover every error that can reach the `on fail`. To act on one kind only, catch a wide type and branch with `is`. |
| E11 | `distinct` and diamond flattening | With `distinct` types `DA`, `DB *DA`, `DC *DA`, a class that includes `*DB` and writes out `fc()` is `DA` and `DB` but **not** `DC`. Including both `*DB` and `*DC` is still `redeclared symbol 'fa'`. A class can't belong to two `distinct` types that share a parent. |
| E12 | `toString()` on objects | `x.toString()` on a class without a `toString()` method is a compile error (`undefined method 'toString' in object 'Plain'`). If the class defines `toString()`, then `.toString()` and `io:println(obj)` use it. **Correction (E27):** a string template doesn't accept an object, even one with `toString()`; this experiment's template called `.toString()` explicitly. Through `any`, an object without one prints as `object Plain`. Arrays print as `[0,1]` (Go prints `[0 1]`). |
| E13 | Method names `string`, `'string`, `'init`, `_` | `function string()` in a class is a parse error. `function 'string()` compiles and is callable as `t.'string()`. A method can't be named `init` even when quoted: `'init` is still the constructor (`object 'init' method call is allowed only within the type descriptor`). A parameter can't be named `_` (`'_' is a keyword`). |
| E14 | Isolated class fields | `isolated class C { int state = 0; ... }` fails: `invalid non-private mutable field in an 'isolated' object`. Isolated classes need `private` mutable fields, which conflicts with E2c (private members block inclusion). |
| E15 | String-literal escapes | Rejected: `\u{D800}` (`unicode code point 'D800' out of allowed range`), `\0`, `\b`, `\f` and `\'` (`invalid escape sequence`). Per the spec, the accepted escapes are `\t`, `\n`, `\r`, `\\`, `\"` and `\u{...}` for non-surrogate code points (only the rejections were tested). |
| E16 | Arrays without filler values | Writing at index 3 of an empty `NoDefault[]` (a class whose `init` takes an argument) panics: `IllegalListInsertion ... cannot be expanded into array of length 4 without filler values`. For `Tok?[]` the gap fills with `()`. Go's `make([]T, n)` for object or interface elements needs `T?[]` or sequential `push`. |
| E17 | int edge cases | Unary `-int:MIN_VALUE` does **not** panic; it returns `-9223372036854775808`. Binary `int:MIN_VALUE - 1` panics. `int:abs(int:MIN_VALUE)` panics. The literal `-9223372036854775808` is rejected (`'9223372036854775808' is out of range for 'int'`); use `int:MIN_VALUE`. `~0x3f` is -64 (Go's `^x` is Ballerina's `~x`). |
| E18 | Module initialization order | Module-level variable initializers run before the module's `function init()`. A variable computed from a value set in `init()` sees the old value. This is the same order Go uses (package variables, then `init()`). |
| E19 | Map operations, string replace | `m.remove(k)` panics on a missing key (`KeyNotFound`). `m.removeIfHasKey(k)` returns `()` instead. `m[k]` on a missing key gives `()`. `lang.string` has no `replace` (`undefined function 'replace' in type 'string'`). |
| E20 | Do non-isolated strands interleave? | Yes. With `runtime:sleep(0.001)` between a read and a write, 4 non-isolated strands from a plain `start` lost updates (50/200), so they interleave at yield points. With `@strand {thread: "any"}` (deprecated but supported), non-isolated strands also ran in parallel (319679/400000). |
| E21 | Control flow and scoping | `match` with constant alternatives `A\|B =>` works. **`break` inside a `match` arm inside a loop exits the loop** (the loop ran once), whereas Go's `break` inside `switch` only leaves the switch. A standalone `do { }` block gives a scope. Closures capture locals by reference and can mutate them. Rest parameters `int... xs` work. **Shadowing a local in an inner block is an error** (`redeclared symbol 'x'`). **An unused import is an error** (`unused module prefix`). `typeof x === Sub` is false even when `x` is a `Sub`, and `==` isn't defined on typedesc values, so there is no exact-type test through typedesc identity (but see E29 for type names). |
| E22 | Narrowing an optional object field | `if self.x !is () { return self.x + 1; }` fails: `incompatible types: expected 'int', found 'int?'`. Narrowing applies to local variables, not to field accesses. Copying the field to a local first works (e22b). |
| E23 | Including a child object type and its parent | With `CharStream` including `IntStream`, a class that includes both `*CharStream` and `*IntStream` fails: `redeclared symbol 'consume'`. Including only `*CharStream` makes the class an `IntStream` too. |
| E24 | Unnamed parameters in an object type | `public function LA(int) returns int;` fails: `missing identifier`. Parameters need names. The reviewer also found that an implementing class may use different parameter names. |
| E25 | Function-local `const` | `constant declarations are allowed only at module level`. |
| E26 | `setLength` after `pop`/`shift` | **A runtime bug in 2201.14.2:** growing an array with `setLength` after `pop` or `shift` brings old values back instead of filling. `[10,20,30]`, `pop()`, `setLength(4)` gives `[10,20,30,0]`. After `shift()` it gives `[20,30,30,0]`. Writing past the end after `pop` (`d[3] = 99` gives `[10,20,30,99]`) also brings the old value back. `pop` then `push`, `setLength` that shrinks then grows (`[10,0,0]`), and `setLength` on a fresh array (`[0,0,0]`) behave correctly. |
| E27 | Objects in string templates, `value:toString` | `` string `${l}` `` with an object `l` fails, even when its class defines `toString()`: `incompatible types: expected '(int\|float\|decimal\|string\|boolean)', found 'Leaf'`. `value:toString(x)` compiles for any value. On an interface-typed value whose class has `toString()`, it calls that method (`Leaf(7)`). On a class without one, it gives `object NoToString`, and on `()` it gives the empty string (Go's `fmt.Sprint(nil)` gives `<nil>`). |
| E28 | `fail e;` and the function's return type | `fail e;` inside `on fail` in a function that returns `int` fails: `invalid usage of the 'fail' expression operator: no matching error return type(s) in the enclosing invokable`. Re-raising needs an error in the return type. |
| E29 | Type names, `any[]` helpers, iteration, module variables | `(typeof a).toString()` and `ExprCtx.toString()` both give `typedesc ExprCtx`, so comparing those strings is an exact-class test; for a `SubExprCtx` it is false. Only a single-module program was tested; the name format for classes in another module is unknown. `(typeof a1) === (typeof a2)` is false for two instances of one class. `sortSlice(any[] s, function (any, any) returns boolean less)` accepts an `Item[]` and sorts it in place. `foreach var [k, v] in m.entries()` works. `0 ..< 0` and `0 ..< -1` run zero times. `var [x, ok] = pair();` destructures a tuple. `public int` and `public final error` module variables compile (the reviewer confirmed this in a package too). |
| E30 | `toString` that takes arguments | A class whose only `toString` is `toString(string[] ruleNames, Ctx? stop)` compiles and the method is callable. `value:toString(c)` and `io:println(c)` ignore it and print `object Ctx`. |
| E31 | An array literal whose only contextual type is `any` | It gets the inherent type `(any\|error)[]`, so `v is any[]` is false (and `v is anydata[]` too). A typed array (`int[][]`) is an `any[]`. Helpers that test for lists use `(any\|error)[]` (`goutil.bal`'s `sprint`). Found during the bootstrap, 2026-11-30. |
| E32 | Out-of-range code points; `value:toString` inside a package | `string:fromCodePointInt` and `fromCodePointInts` keep only the low 32 bits of the argument before checking it: `0x100000041` and `-4294967231` give `"A"`, `int:MIN_VALUE` gives `"\u{0}"`, while `-1` and `0x110000` are still errors. Callers that need U+FFFD for every invalid value check the range first (`goutil.bal`'s `stringFromRune`). Separately, inside a package (in its code or its tests) `value:toString` on an object without `toString()` gives `object <module>:Plain`, e.g. `object antlr4:Plain` (E27's single-file program gave `object NoToString`), and `(typeof x).toString()` gives `typedesc <module>:Plain` (E29's single-file program gave no prefix; re-checked in a scratch package, 2026-11-30). Found by the third review (R3-1) and in the bootstrap tests, 2026-11-30. |
| E33 | Module variable from a struct literal; `bal` exit codes on Windows | Calling an anonymous function inline in an initializer, `T v = (function () returns T { ... })();`, is a parse error (`missing binary operator`). A named module function that does `T t = new;`, assigns the fields and returns `t` works as the initializer (e33b). Separately, `bal build` and `bal run` (the `bal.bat` wrapper) **exit 0 when compilation fails** when started as a process, from PowerShell or `Start-Process`; only `call bal ...` inside `cmd` sees errorlevel 1, because `bal.bat` ends with a bare `exit /b`. Judge a build by its output (`ERROR [` lines, `error: compilation contains errors`), not by its exit code. Found while porting `atn_deserialization_options.go`, 2026-12-01. |
| E34 | Parameters, and constructs used by `utils.bal` | Assigning to a function parameter is a compile error: `cannot assign a value to function argument 'key'` (parameters are final). A method may be named `'equals` (quoted, since `equals` is a query keyword) or `or`. `self.data[0] \|= x`, `h ^= 3` and the other compound bitwise assignments work. `setLength(2)` on a fresh `any[]` fills it with `()`. Found while porting `utils.go`, 2026-12-01. |
| E35 | `#` documentation comments | Once a function has a `#` doc comment, the compiler warns for every parameter without a `# + name - ...` line (`undocumented parameter 'a'`), for a missing `# + return - ...` (`undocumented return parameter`), and for a documented parameter that doesn't exist (`no such documentable parameter 'c'`). A function with no `#` comment, or with only `//` comments, gets no warning. Checked 2026-12-01, for the question of using `#` docs instead of Q9's `//` comments. |
| E36 | Decoding bytes to text | `io:fileReadString` decodes malformed UTF-8 the way Java's `CharStreams.fromFileName` does, with the JVM's UTF-8 decoder: one U+FFFD per truncated prefix, and one for a 3-byte encoded surrogate (which Unicode's maximal-subpart rule would count as 3), so `61 E2 82 62` gives `61 FFFD 62`, the encoded surrogate `61 ED A0 80 62` gives `61 FFFD 62`, and a truncated `61 F0 9F 98` gives `61 FFFD`. A UTF-8 BOM is kept as U+FEFF, and a missing file returns an `io:Error`. Go's `bufio.ReadRune` gives one U+FFFD **per byte** in the first three cases (2, 3 and 3). `string:fromBytes` returns an error for any malformed input. Review PORTING_REVIEW_Q21.md compared 19 inputs across Java, Go and Ballerina; I re-checked these four and the missing file, 2026-12-01. |
| E37 | `getCodePoint` on text with many non-BMP characters | Reading every code point of a string with `s.getCodePoint(i)` costs time linear in the number of non-BMP characters before `i`, so a full pass is quadratic: with 10% non-BMP characters, 50k code points took 0.11 s, 100k 0.23 s and 200k 0.88 s. `toCodePointInts()` and indexing the `int[]` took 0.005 to 0.011 s for the same strings, conversion included. On 1M ASCII characters, `getCodePoint` took 0.027 s and the `int[]` route 0.050 s. Found by review R-12to13-1 (which measured 26 s for 1M code points with 100k emoji); re-measured 2026-12-01. |
| E38 | Tree shapes (`tree.go`) | A public `distinct` object type may declare a non-public method (`function errorNode();`, Go's marker), and classes in the module implement it. With `TerminalNode` and `ErrorNode` `distinct`, `is ErrorNode` is true for the error-node class (which includes `*ErrorNode` and delegates to a terminal node), false for the terminal-node class, and a class with all of `TerminalNode`'s members but no inclusion is neither. A method may pass `self` as an object-typed argument, and a base visitor that passes `virt is () ? self : virt` to `accept` reaches the derived visitor's methods once the derived `init` sets `self.base.virt = self`. Checked while porting `tree.go`, 2026-12-01. |
| E39 | Narrowing by a loop condition | A local narrowed by `while x != ()` (or `!is ()`, or `!(x is ())`) can't be assigned inside a nested loop unless a `break` follows the assignment: `invalid attempt to assign a value to a variable narrowed outside the loop`. `while x !== ()` doesn't narrow, so the assignment compiles, and the body casts `<T>x` where it uses `x`. Found while porting `IterativeParseTreeWalker.Walk` (`tree.go:263-302`), 2026-12-01. |
| E40 | A class returned by a method of an object type in the same type cycle | In the runtime package, declaring `ParserRuleContext.addTokenNode` to return the class `TerminalNodeImpl` (and `addErrorNode` to return `ErrorNodeImpl`), as Go does, made both classes stop being subtypes of `TerminalNode`, `ParseTree` and even `Tree`, including inside their own methods (`v.visitTerminal(self)`: `incompatible types: expected 'TerminalNode', found 'TerminalNodeImpl'`). The result depends on file order: with `parser_rule_context.bal` renamed to sort after `tree.bal`, the package compiled but the tests still failed. Making `TerminalNode`/`ErrorNode` non-distinct and filling out the `RecognitionException` stub did not help. Returning the object types `TerminalNode`/`ErrorNode` instead compiles cleanly. A one-file program and a two-file package with the same shape did **not** reproduce it, so the trigger is not fully known; it looks like a type-checker bug with classes inside a large recursive type cycle. Rule (section 3.5): object types return object types, not classes. Found while porting `parser_rule_context.go`, 2026-12-02. **Second case (2026-12-03):** with `ATNState.getATN()` returning the class `ATN` (Go's `*ATN`, which has no interface), and `ATN`'s fields typed as the state classes (`RuleStartState?[]`, `RuleStopState?[]`, `TokensStartState?[]`, `map<TokensStartState>`), the package compiled but in the tests `RuleStopState` was no longer a `Collectable` and `RuleStartState` no longer an `ATNState`. Typing those four fields with the object type `ATNState` made it compile and pass. A small package with the same shape (`e40c`) passed without the change. Rule (section 3.5): a class that an object type's method returns declares its fields with object types, not with classes that include an object type. **Reproduced (review R-14to21-3, re-checked 2026-12-03):** six-line single-file programs fail (`e40d`, `e40e`, `e40f`). The trigger needs a class `A` that includes an object type `I` and is resolved before a class `C` that appears in `I`'s method signatures, either as a **result or a parameter type**, or as the type of a field of a class in those signatures, while `C` has a field that leads back into the cycle (`TokImpl.parent: Ctx?`, `RuleStopState.base`). `C` then loses its own inclusions and stops being a subtype of every object type it includes. Moving `A` after `C` hides it, which is why it depends on file order; `distinct` makes no difference. The earlier small repros lacked the separate class `A`. Rules (section 3.5, broadened 2026-12-03 with approval): a class that includes an object type must not appear in an object type's method signature (the object type goes there instead), and a class that does appear, one that includes no object type (`Interval`, `IntervalSet`, `TokenSourceCharStreamPair`, `ATN`), must not have fields typed with a class that includes an object type. |
| E41 | Type tests on classes with identical members | Classes are structural too: with two plain classes `PlainA` and `PlainB` that have the same fields and methods, `new PlainB() is PlainA` is true. Declared `distinct class`, the test is nominal (`DistB` is not `DistA`), and a distinct class still belongs to a non-distinct object type it includes (`is ATNState`). Checked while porting `atn_state.go`, whose `RuleStopState`, `BasicState` and `StarLoopbackState` have identical members, 2026-12-03. |
| E42 | Nested `lock` statements, `return` inside `lock` | In non-isolated code, a function holding one `lock` statement can call a function that enters another `lock` statement without deadlocking, and `return` inside `lock` releases it (the program printed both results). `outer` is a keyword (`invalid token 'outer'` as a function name). Checked for `ATN.NextTokensNoContext`, which holds Go's `a.mu` for its whole body, 2026-12-03. |
| E43 | Module-variable initialization order across files | In a two-file package, a module variable in the file that sorts first (`EMPTY = emptyLiteral()`) whose initializer reaches variables of the other file only through function calls (`calculateEmptyHash()` reading `emptyHash = computeHash()`, and an id counter) saw their initialized values: the compiler orders module-variable initializers by dependency, through function bodies, not by file. Separately, a class field's default can't call a non-isolated function (`invalid invocation of a non-isolated function in the initializer of an object field`), so a per-object id from a module counter must be assigned in each constructor. Checked for Go's `init()`-set `_emptyPredictionContextHash` (K10) and the context ids (D65), 2026-12-03. |
| E44 | Narrowing after replacing nil with a default | `T? x = x0; if x is () { x = d; } x.m();` fails: `undefined function 'm' in type 'T?'`; the assignment inside the `if` doesn't narrow `x` afterwards. `T x = x0 is () ? d : x0;` compiles and runs. Found while porting `predictionContextFromRuleContext` (`prediction_context.go:300-302`), 2026-12-03. |
| E45 | Inferred isolation of module variables | In `bal test`, reading the module variables `aConfCompInst`, `atnAltCfgEqInst`, `aConfEqInst` and `atnConfCompInst` (comparator instances whose classes have no mutable fields, never reassigned) failed: `invalid access of an 'isolated' variable outside a 'lock' statement`. `pContextEqInst` and `semctxEqInst`, which non-isolated module code already used, were not affected. The compiler infers a non-public module variable as isolated when nothing in the module stops it, so test code that reads such a variable needs its own instance (or a `lock`). The module's own non-isolated code was unaffected. Found while testing `comparators.go`, 2026-12-03. |
| T1 | Build and run cost | See section 4. |

---

## 2. Naming map

### Files and modules

| Go | Ballerina |
|----|-----------|
| Module `github.com/antlr4-go/antlr/v4`, package `antlr` | One Ballerina package in `runtime/Ballerina`, default module only. Org `antlr`, package `antlr4` (Q1, decided), imported by generated code as `import antlr/antlr4 as antlr;` so references read `antlr:BaseParser`, like Go's `antlr.BaseParser`. |
| `foo_bar.go` | `runtime/Ballerina/foo_bar.bal`: same stem, one file per Go file. A Go file that is split or merged is a deviation. |
| `antlrdoc.go` (package docs) | `runtime/Ballerina/README.md`, the package documentation file that `bal pack` uses by default in 2201.14.2 (it warns that `Package.md` is no longer the default). Changed from `Package.md`, approved 2026-11-30 (review 3, R3-3). |
| `go.mod` | `runtime/Ballerina/Ballerina.toml`, with no `[build-options] observabilityIncluded` (`bal new` adds it and it pulls in extra packages; section 4 and Q19). |
| Go-only files (jcollect.go, mutex*.go, *statistics.go, stats_data.go) | `jcollect.go` is ported; `mutex*.go` are dropped in favour of `lock` blocks; the three statistics files are dropped, with the stats code in `jcollect.go` (D4). All decided under Q17. |
| Helpers with no Go counterpart (`int32.bal`, `goutil.bal`; section 3) | New files, each recorded as one deviation. Created in the bootstrap task (section 5, step 0). |

### Identifiers

| Go | Ballerina | Notes |
|----|-----------|-------|
| Exported type `BaseParser`, `Token` | Same name: `BaseParser`, `Token` | Interfaces become object types, structs become classes. |
| Exported func or method `GetText` | `public function getText` | Lower-case the **first letter only**: `GetATN` → `getATN`, `NewBaseParser` → `newBaseParser`. All-capital names stay unchanged: `LA`, `LT` (these match Java). |
| Unexported func or method `getText` | `function getText` (no `public`) | Without a qualifier, a symbol is visible across the module, like Go's package scope. |
| Exported field `Interpreter` | `public` field `interpreter` | Same first-letter rule. |
| Unexported field `text` | Field `text` with no qualifier | **Never `private`** in the first pass, because it would block inclusion (E2c). Isolated classes need private fields instead (E14, Q5). |
| Field with a leading underscore, `_SyntaxErrors` | `_SyntaxErrors` | Kept verbatim. Leading-underscore names are legal (E9). |
| Package-level `var` (exported `CommonTokenFactoryDEFAULT`, `ATNInvalidAltNumber`, or unexported) | Module-level variable with the same name, verbatim | Like constants, so they can be grepped against Go. Exported ones get `public`: `public` mutable and `public final` module variables compile (E29). Per the reviewer (not re-checked), the compiler warns when a public variable has a non-public type, so the type must be public too. |
| Unexported type used in an exported signature (`runtimeOption` and `runtimeConfiguration` in `configuration.go`'s `With...` functions) | The type keeps its name but gets `public`; its unexported fields stay without a qualifier, so other modules still can't reach them | Go allows this; Ballerina compiles it but warns `attempt to expose non-public symbol` for every use (measured 2026-12-01 in `configuration.bal`). Keep builds free of warnings, so new ones are noticed. Record each type. (Added 2026-12-01.) |
| Receiver `b *BaseLexer`, `p *BaseParser`, or unnamed (`func (*InputStream) M()`, `input_stream.go:150`) | `self` | |
| Parameters: grouped `(a, b int)`, unnamed in an interface method (`LA(int) int`, `int_stream.go:9`) | `int a, int b`. An unnamed parameter takes the name used by the Go implementation (or, if there are several, the Java declaration) | Object-type parameters need names (E24); the implementing class may use different names. |
| Constructor `NewX(args) *X` | `public function newX(args) returns X` that builds the object with `new` | The function and its body are kept as written, and the class `init` stays minimal. |
| In-place initializer `InitX(&x.Embedded, ...)` | `function initX(X x, ...)` | |
| Constants `TokenEOF`, `LexerSkip`, `ATNStateBasic` | `public const int TokenEOF = -1;`, same names | Names are kept verbatim so they can be grepped against Go. |
| `iota` enumerations | `const` declarations with explicit values | Write out the value `iota` would have produced. |
| Grouped `const ( ... )` / `var ( ... )` blocks (`token.go:55-77`) | One declaration per name, in the same order, with the group's comments kept | |
| Named non-struct type with methods (`type X int` + `func (x X) M()`) | `public type X int;` plus `function xM(X x)` | Ballerina can't attach methods to a non-object type. Record each one as a deviation. A pointer-receiver method that reassigns the value (`IntStack.Pop`: `*s = (*s)[0:l]`, `utils.go:44`) must mutate the array in place (`s.pop()`, `s.push(e)`); reassigning the parameter wouldn't reach the caller. |
| Zero-argument `String() string` method | `toString()` (Q7, decided), so that `.toString()` and `io:println` pick it up (E12). Record it as a naming deviation. | String templates don't call it (E27). |
| `String(...)` with arguments (3: `dfa.go:161`, `parser_rule_context.go:324`, `rule_context.go:39`) | `toString(...)` with the same parameters (Q7, decided), which compiles (E30) and matches Java's `toString(List<String>, RuleContext)`. None of these types also has a zero-argument `String()`. | `value:toString` and `io:println` ignore a `toString` that takes arguments (E30). |
| Name that is a Ballerina keyword | Quoted identifier: `'match`, `'equals`, `'type`, `'start`, `'source`, `'lock`, `'rollback`, and locals such as `'is` (`input_stream.go:27`) | Never rename a keyword clash; quote it. Known hits are in E7. Exceptions that can't be quoted: `init` as a method name (E13; rename and record it) and `_` as a name (next row). |
| Go code that assigns to a parameter (`key = "k-" + key`, `utils.go:214`; `s = strings.Replace(s, ...)`, `utils.go:235`) | Rename the parameter `<name>0` and make the first statement `T <name> = <name>0;`, so the rest of the body stays as Go wrote it | Ballerina parameters are final (E34). Only parameters the body assigns are renamed. If `<name>0` is already used in the function, add another `0` (`<name>00`). The rename doesn't need a D entry, but it isn't invisible: Ballerina has named arguments, so a public function shows `<name>0` to named-argument callers and in phase 5's `#` docs (`escapeWhitespace(s0, ...)`). That is accepted to keep bodies line for line with Go; phase 5 may revisit public names. (Added 2026-12-01; fallback and caveat added 2026-12-01, approved, review R-2to11-9.) |
| Blank parameter `_` | `_p1`, `_p2`, ... in parameter order | `_` is a keyword (E13). |
| Local that shadows an outer local (Go `:=` in an inner scope) | Rename the inner one by appending `2` (then `3`, ...) | Ballerina forbids shadowing (E21). Record each case as a naming deviation. |
| Field/method name clash (8 cases, E7) | Keep the method name (it is API) and rename the field with a trailing underscore (`index_`) (Q7, decided). Record each case as a deviation. |
| Variable/function clash (`defaultATNDeserializationOptions`, E7) | Rename the variable with a trailing underscore (Q7, decided). Record it as a deviation. |
| `GetChild`/`getChild` on BaseParserRuleContext | Keep `getChild(i)` and rename the unexported one `getTypedChild` (Q7, decided). Record it as a deviation. |
| Java overloads | Use the Go names | Go has no overloading either, and has already given each overload its own name. |
| Go comments and doc comments | Kept verbatim as `//` comments, including the contents of `/* ... */` blocks | Ballerina has only `//` comments. No conversion to Ballerina `#` docs (Q9, decided). |

---

## 3. Construct map

### 3.1 Integers (E1, E17)

- Go `int` → Ballerina `int`. Both are 64-bit, but **Ballerina panics on binary overflow where Go wraps silently**. Unary minus is the exception: `-int:MIN_VALUE` doesn't panic (E17).
- Wherever Go (or Java, as the semantic reference) relies on wrap-around, use the helpers in `int32.bal`. That covers MurmurHash, `hashCode`-style `31*h + x`, and `uint32` arithmetic. `ATNConfigSet.hashCodeConfigs` loops over every config, so it overflows 64 bits and would panic with `NumberOverflow` if ported verbatim. `ATNConfigComparator.Hash1` (`comparators.go:78-85`) has only three steps and can't overflow 64 bits, but its value still differs from Java's 32-bit wrapped result (Q8). The helpers, verified in E1:
  `toInt32(x)` (reinterpret the low 32 bits as signed), `mul32`, `add32`, `sub32`, `shl32` (count masked to 5 bits), `ushr32` (Java `>>>`), and `shr32`, which must apply `toInt32` to its input before shifting.
  `mul32` splits one operand into 16-bit halves, because a full 32×32-bit product can exceed 2^63 and panic.
- Which values to produce was a Java/Go disagreement. Decided (Q8): Java's signed 32-bit results, through these helpers, both for MurmurHash and for `31*h + x` hashes. Record each such function as a java-over-go deviation (K1, K27).
- Go `uint64` (BitSet words) → `int`. Go's `>>` on an unsigned value → `>>>`. Go's `<`/`>` on unsigned values must not be ported as signed comparisons when the top bit can be set; record any such spot. Go `x << 64` is 0, but Ballerina's is `x` (the count is masked).
- Go `^x` (bitwise NOT) → `~x` (E17). Go has no `&^` in the runtime.
- `math/bits.OnesCount64` / `TrailingZeros64` → helpers in `goutil.bal`, written with `>>>` so a set bit 63 terminates.
- Don't use `int:Signed32` and similar subtypes for wrap-around: a conversion into them panics (E1).
- Generated code must never emit the literal `-9223372036854775808`; it must emit `int:MIN_VALUE` (E17).

### 3.2 Reusing implementation without inheritance (E2, E11)

What E2 and E11 established:
- Class inclusion `*BaseX` copies only field declarations: no bodies and no defaults (E2a, E2b). It gives no reuse.
- Object-type inclusion `*Parser` in a class makes the compiler check that every method is implemented (E2a's error). **Rule: every class includes the object type(s) of the Go interfaces it implements, but only the most specific ones**, so missing methods are compile errors. Never also include a parent that a child already includes (`*CharStream` and `*IntStream` together is `redeclared symbol`, E23); the class is still a member of the parent type. **Exception (approved 2026-12-03):** a class that the E40 rules in section 3.5 forbid from including an object type (it is the type of a field of a class that appears in an object type's method signature, e.g. `ATNConfig` in `ATNConfigSet`, which `ErrorListener` names) leaves out the `*I` of the Go interface it implements (`Collectable`) and is a member of it by its members alone (structural typing, E2e). Record each case.
- Diamond inclusion is illegal (E2d). **Rule: when a Go interface embeds several non-`distinct` interfaces with a common parent, include one and write out the other members.** Structural typing keeps the class assignable to all of them. This **does not work for `distinct` types** (E11), so a `distinct` hierarchy must stay tree-shaped.
- Structural `is` checks can give false positives (E2e). **Rule: where Go uses a type switch or type assertion to tell apart interfaces that are structurally equal or nested (e.g. `TerminalNode` vs `ErrorNode`), make those object types `distinct` and record it.** Only such type-tested hierarchies, checked type by type for diamonds (Q6, decided; making every type distinct is impractical, E11).

How to replace Go struct embedding (`BaseRecognizer` → `BaseParser` → generated parser): **Pattern 1 is decided for the runtime** (Q2). How generated parsers and contexts use it is still **OPEN Q2**. The candidates, all of which work (E2d):

| Pattern | Shape | Fidelity to Go | Cost |
|---------|-------|----------------|------|
| 1. Composition + delegation (decided for the runtime, Q2) | Go's embedded `*BaseRecognizer` becomes a field `BaseRecognizer base`. Every promoted method becomes a one-line delegation `function getState() returns int => self.base.getState();`. Go's `Virt` back-pointer (only `BaseLexer` has one) stays a `virt` field set in the derived constructor. | Highest. Each Go struct maps to one class with the same fields and bodies. Promoted field access `p.state` becomes `self.base.state`. Virtual dispatch exists only where Go has it (`Virt`, or calls through interface-typed values), which matches what Go does today. | One delegation per promoted method. Go's generated parser passes `this` (the derived object) to the ATN simulator and the error strategy, which is how `Sempred`/`Action`/`GetRuleNames` reach generated code. Go's `BaseParser` has no `Virt` field. Passing `self.base` instead would need a new `virt` field on `BaseParser` (a deviation). Generated `<Rule>Context` classes each embed `BaseParserRuleContext` (Go.stg:1146, 1288), so full delegation adds roughly 30 methods per context class. Both points affect per-test build time (section 4). |
| 2. Object type + module functions | Fields are declared once in an object type, method bodies become module functions over that type, and classes forward to them. | Lower. Methods become functions, which changes the structure of every file. | Same number of forwarding methods. Virtual dispatch comes free through `self`. |
| 3. Class inclusion | `*BaseParser` | No reuse at all (E2a, E2b). | Rejected. |

### 3.3 Errors, panics and exceptions (E3, E10)

Facts this mapping rests on:
- An error's detail **cannot reference the recognizer, context, token, input stream or config set** (E3a). Java's `RecognitionException` carries all of these.
- `do { ... check ... } on fail` catches every error that `check` or `fail` raises inside the block, from nested loops too (E3b-2). **It is not a selective catch**: the `on fail` type must cover all of them (E10). To handle one kind only, write `on fail error e { if e is X { ... } else { fail e; } }` (or `return e;`). Re-raising with `fail e;` or `return e;` needs an error in the function's return type (E28).
- Ballerina has **no `finally`**. Code placed after the `do`/`on fail` runs after both the normal and the caught path, but not after a `return` inside `do`, and not after a panic.
- `on fail` doesn't catch panics, and `trap` catches all panics, runtime ones included (E3b-5).

Mapping:

| Source construct | Ballerina |
|------------------|-----------|
| Go `panic("message")` (programming errors: "Not implemented!", "No predicate with index: ...") | `panic error("message")` with the message kept verbatim. |
| Go `defer func(){ if e := recover(); e != nil { if re, ok := e.(RecognitionException); ok {...} } }()` (`BaseLexer.safeMatch`) | **OPEN Q3b** decides the mechanism. Under Q3b option (a), the shape is `T\|error r = trap expr;`, then `if r is <ours> {...} else if r is error { panic r; }`; the re-panic is needed because `trap` also catches runtime panics. Under option (b), the panic becomes a returned error and `safeMatch` tests the result instead of trapping. Note: Go's `safeMatch` silently swallows non-RecognitionException panics (logged as K23). |
| Go parser path: `recognizer.SetError(e)` / `if p.HasError() { goto errorExit }` / label `errorExit:` | Decided (Q3a, option (c)): the exception stays an object (a class, as in Go errors.go) stored by `setError`. `goto errorExit` becomes `check p.errorCheck();`, which returns a sentinel error when `hasError()`, and the `errorExit:` block becomes the `on fail` clause of a `do` wrapping the rule body (verified shape: E3b-4). A second sentinel, `ParseCancellationError`, is re-raised from `on fail` so that bail unwinds with its cause, as in Java (Go's bail path is broken, K3). Rule functions therefore return `<Rule>Context\|error` (E28). |
| Go `defer` (18 sites) | Run the deferred code explicitly on every exit path, normal and error. Go evaluates a deferred call's **arguments** when `defer` runs, but a deferred **closure** reads variables at exit time: preserve whichever the Go code relies on (e.g. `lexer_action_executor.go:122` reads `requiresSeek` at exit). Panics bypass the cleanup, whereas Go's defer would still run. Record each case. |
| Go named return values, including `defer` that modifies them (`lexer.go:166`) | An ordinary local, declared at the top with Go's zero value and returned at every `return`. |
| Exception types (`RecognitionException`, `InputMisMatchException`, `NoViableAltException`, `LexerNoViableAltException`, `FailedPredicateException`, `ParseCancellationException`) | Go interface → object type, Go struct → class, keeping Go's names (Q3a). The sentinels that carry control flow are `distinct` error types holding no payload (E3a, E3b-1). |
| Go `error` return values (e.g. `IntStack.Pop() (int, error)`) | Return `T\|error`, and callers use `check` or test with `is error`. |
| `errors.New("msg")`, including package-level sentinels (`var ErrEmptyStack = errors.New("stack is empty")`, `utils.go:36`) | `error("msg")`; a sentinel becomes `public final error ErrEmptyStack = error("stack is empty");` (E29). Go compares sentinels with `==`; compare with `===`, which is true for the same sentinel and false for another error with the same message (e29b). |
| Go `(int, RecognitionException)` returns (`parser_atn_simulator.go:214, 418`) | Tuple `[int, RecognitionException?]` (section 3.5), not an error union, because the exception is an object. |

### 3.4 Strings, code points and formatting (E4, E12, E15, E27, E32)

- Go `[]rune` / Java code-point streams → Ballerina `int[]` from `toCodePointInts()` whenever the text is read by position; a `string` only when it is kept whole, compared or sliced once. Reading a string by position with `getCodePoint` is quadratic when it holds many non-BMP characters (E37). (Changed 2026-12-01, approved; review R-12to13-1.) Token start/stop indexes are code-point indexes, matching Go runes and Java's `CodePointCharStream`. Go `string(runeSlice)` → a helper over `string:fromCodePointInts`.
- Go `rune` → `int`. Go rune literals (`'\n'`, `'>'`) → their code point as an `int` (`10`, `62`), with the literal kept in a trailing comment: `10 // '\n'`. `'` starts a quoted identifier in Ballerina.
- `string(r)` → `string:fromCodePointInt(r)`, which returns an error for invalid code points (but checks only the low 32 bits, E32), where Go's `string(rune(x))` gives U+FFFD. Port each call with the `goutil.bal` helper that reproduces Go's U+FFFD result (`stringFromRune`, or `stringFromRunes` for a `[]rune`), which checks the range itself. Where Java would instead produce a lone surrogate, record the difference.
- Go `strings.Builder`, `bytes.Buffer` and Java `StringBuilder` → push onto `string[]` and finish with `string:'join("", ...parts)`. **Never `+=` in a loop** (16× slower at 200k appends, E4). `sb.WriteString(s)` → `parts.push(s)`; `sb.WriteByte('\'')` / `sb.WriteRune(r)` → push the one-character string (`"'"`, or the U+FFFD helper below for a rune); `sb.Reset()` → `parts = [];`.
- Go `strings.Join(vals, sep)` → `string:'join(sep, ...vals)`.
- Go string literals: `\uXXXX` → `\u{XXXX}` (e.g. `"·"`, `utils.go:239`). The escapes Ballerina rejects (E15) follow the generated-literal rule below.
- Go string slicing `s[a:b]` indexes bytes, Ballerina's `s.substring(a, b)` indexes code points. They agree on ASCII text; record any site where the string can hold non-ASCII text.
- Go `strings.Replace(s, old, new, -1)` (13 calls) → the `goutil.bal` helper `replaceAll(s, old, new)`. `lang.string` has no replace (E19), and `lang.regexp` would treat `old` as a pattern.
- Formatting must reproduce Go's output text exactly. Where Go's text differs from Java's and reaches test output, that is a K entry.
  - `strconv.Itoa(i)`, `fmt.Sprint(i)` on an `int`, `boolean` or `string` → `i.toString()`.
  - `fmt.Sprint(obj)` on an object (31 `fmt.Sprint` calls in the runtime, many on objects) → `obj.toString()` when the **static** type declares `toString()` (Q7, E12). When it doesn't (an interface such as `TerminalNode` without `String()`, `utils.go:249`, or `any`), use the `goutil.bal` helper `sprint(any|error v)`, which returns `"<nil>"` for `()`, Go's `[a b]` format for lists, `message()` for an error (Go prints `err.Error()`), and `value:toString(v)` otherwise. `value:toString` calls the dynamic class's `toString()` (E27), but gives `""` for `()` where Go prints `<nil>`. Go's `fmt.Sprint` calls `String()` when the type has one.
  - `fmt.Sprint` / `%v` on a slice → the `goutil.bal` helper `sprintSlice`, which prints Go's `[a b]` format. Ballerina's array `toString()` prints `[a,b]` (E12).
  - Known differences between `sprint` and Go's `fmt.Sprint` (review 3, R3-6): a typed nil slice (`T[]?` holding `()`) gives `"<nil>"` where Go gives `"[]"`; an object without a zero-argument `toString()` gives `object antlr4:Name` (E32) where Go prints the struct (`&{...}`); a map gives `{"a":1}` where Go gives `map[a:1]`; floats give `1.0`, `Infinity` where Go gives `1`, `+Inf`. In the runtime only `trees.go:69` can reach the object case outside debug output (K28); the others are debug output or unused. Check each `sprint` call site against this list.
  - `fmt.Sprintf` → concatenation or `string \`...${x}...\`` templates, verb by verb: `%d`, `%s`, `%v` as above, `%q` with a quoting helper. A template accepts only `int`, `float`, `decimal`, `string` and `boolean`, so an object needs an explicit `.toString()` or `sprint(...)` inside `${...}` (E27).
- Generated string literals: only `\t`, `\n`, `\r`, `\\`, `\"` and `\u{...}` (non-surrogate) are legal (E15). `\b` → `\u{8}`, `\f` → `\u{C}`, `\0` → `\u{0}`, and a single quote stays unescaped. This is done in `BallerinaTarget` by overriding the protected `appendUnicodeEscapedCodePoint` (`Target.java:209-211`), `getTargetCharValueEscape`, and the string-literal conversion. No change to the shared `UnicodeEscapes.java` is needed (Q13).
- Ordering: comparing strings by code point differs from Java's UTF-16 order for supplementary characters. Wherever the runtime sorts strings that reach the test output, record it.
- Go `fmt.Fprintln(os.Stderr, ...)` → `io:fprintln(io:stderr, ...)`. Go `fmt.Println` → `io:println`.

### 3.5 Nil and optionals, interfaces, generics, collections (E5, E16, E19, E21, E22, E26)

| Go / Java | Ballerina |
|-----------|-----------|
| Loop whose condition tests a local for nil (`for currentNode != nil`) while a nested loop assigns it (`tree.go:263-302`) | `while x !== () { ... }`, with `<T>x` where the body calls a method on `x`. A narrowing test (`!is ()`, `!= ()`) rejects the inner assignment (E39). Use the narrowing form whenever it compiles. (Added 2026-12-01.) |
| Pointer or interface that may be nil | `T?`, tested with `x is ()` / `x !is ()`, which narrows the type **of a local variable only**. A field (`self.x`, `t.source.tokenSource`) is not narrowed (E22): copy it to a local first, `T? x = self.x; if x !is () { ... x ... }`, and write back to the field if the Go code assigns it. There is no `?.` on objects (E5a): write the explicit `if`. `?:` works. |
| Go code that replaces a nil parameter or local with a default (`if outerContext == nil { outerContext = ParserRuleContextEmpty }`, `prediction_context.go:300-302`) | `T x = x0 is () ? d : x0;` (a parameter is renamed `x0` as in section 2), with Go's statement kept in a comment above it. The `if` form leaves `x` optional (E44). No D entry. (Added 2026-12-03.) |
| nil slice or map that Go tests with `== nil` | `T[]?` / `map<T>?`. Otherwise use a non-optional, initialised `[]` / `{}`. Go's `len(x)` and `range x` accept nil, but Ballerina rejects `.length()` and `foreach` on `T[]?`: narrow a local copy first (E22), e.g. `int n = x is () ? 0 : x.length();`. |
| Struct fields | Every class field gets Go's zero value as its default (`0`, `""`, `false`, `()` for pointers and interfaces, `[]`/`{}` only where the previous row allows), because a field with no default must be set in `init` (E2b). A field holding a struct by value is initialised with that struct's constructor. |
| Struct literal or `new(T)` without a `NewT` function (`TokenSourceCharStreamPair`, `lexer.go:61`) | `T t = new;` followed by one assignment per field named in the literal, in the literal's order. The class `init` stays minimal (section 2). |
| Struct literal with field values as a package-level `var` initializer (`atn_deserialization_options.go:9`, `configuration.go:16`, `jcollect.go:592`, `prediction_context_cache.go:3`) | The module variable is initialized by a call to a module function `<goVarName>Literal()` with the first letter lower-cased (`BasePredictionContextEMPTY` → `basePredictionContextEMPTYLiteral()`), declared right after the variable, whose body applies the previous row and returns the object. A map or slice literal whose elements are struct literals (`jcollect.go:47`) is built whole inside the function the same way (changed 2026-12-01, approved; review R-2to11-9). Statements can't appear at module level, and an anonymous function can't be called inline (E33). Initializing in `init()` instead would change the initialization order (E18). An empty literal `&T{}` is just `new`. Record each one. (Added 2026-12-01.) |
| Value struct with value-receiver methods: `Interval` (`interval_set.go:12-42`) is the only one; `ParseCancellationException` has value receivers but is used through pointers | A class whose instances are **never mutated once stored or shared**, because Go copies the struct on every assignment and Ballerina would share one object. Go mutates an `Interval` field in two places: `interval_set.go:103` writes through the slice (port as `self.intervals[k] = newInterval(v.'start, <old stop>)`, which is the same behaviour), and `interval_set.go:218` writes to a local copy, so in Go the write is lost (part of K19; follow the K19 decision, and never port it as a write to the shared object). |
| Interface | Object type (structural). |
| Interface method whose Go parameter or result is a concrete struct pointer (`ParserRuleContext.AddTokenNode() *TerminalNodeImpl`, `parser_rule_context.go:17-18`; `BlockStartState.setEndState(*BlockEndState)`, `atn_state.go:244`) | Declare that parameter or result as the object type the struct implements (`TerminalNode`, `ATNState`), in the object type and in every implementing class, and cast inside the implementation where the class is needed. A class in an object type's signature can break subtyping of that class across the package (E40). A class with no object type of its own (`Interval`, `IntervalSet`, `ATN`) stays, under the next rule. Record each case. (Added 2026-12-02; parameters added 2026-12-03, approved, review R-14to21-3.) |
| Compile-time interface check `var _ I = &T{}` (`tree.go:59, 96, 108, 189`) | Kept as a `//` comment inside the class, right after the `*I` inclusion, which makes the compiler check the same thing. No D entry. (Added 2026-12-01.) |
| Type assertion `x.(T)` | `<T>x` (panics on failure, as Go does). |
| Fields of a struct that appears in an interface method's signature, as a parameter or result (`ATN`, in `ATNState.GetATN()` and `SetATN(*ATN)`; its `ruleToStartState []*RuleStartState`) | Type every field whose class includes an object type with that object type instead (`ATNState?[]`), and cast where Go uses the class (`<RuleStartState>`); assign class fields through a local, since a cast can't be assigned to. Fields of classes that include no object type (`Interval[]` in `IntervalSet`) may stay. Class-typed fields there can break subtyping of those classes (E40). Record each case. (Added 2026-12-03; parameters added 2026-12-03, approved, review R-14to21-3.) |
| A struct whose pointer type Go tests with `x.(*T)` or a type switch (`*RuleStopState`, `atn_state.go`) | `distinct class T`, when another class in the same family has, or could have, the same members: a plain class is structural, so `is T` would also be true for those (E41). Record each family. (Added 2026-12-03.) |
| `v, ok := x.(T)` / type switch | `if x is T { ... } else if x is U { ... }` chains. A type switch with `default:` first (`error_strategy.go:105`) puts the default in the final `else`. |
| Pointer equality `a == b` on objects | `a === b` (`==` is not defined on objects, E5a). |
| `&s1[0] == &s2[0]` (same backing array, `utils.go:347, 372`) | `s1 === s2`. |
| `*[]T` parameters (`prediction_context.go:667`, `trees.go:114`) | `T[]`. Arrays are already reference values. |
| Struct value copy `*o = *other` (`atn_deserialization_options.go:58`), value structs passed by value | An explicit field-by-field copy into a new or existing object. Record each one. |
| Multiple return values `(A, B)` (13 `(T, bool)` functions, mostly jcollect.go) | Tuple `[A, B]`, destructured with `var [a, b] = f();`. For `(T, bool)` where T is an object, use `[T?, boolean]` with `()` as Go's zero value. |
| `map[*X]Y` (Go) / `IdentityHashMap` (Java) | `map<Y>` keyed by an explicit per-object `id` (from a module counter assigned in the constructor), as `id.toString()`. Ballerina has no identity hash (E5b). |
| `map[int]V`, `map[CollectionSource]V` | `map<V>` keyed by `k.toString()` (E5a). |
| `v, ok := m[k]` | `V? v = m[k];`, with `v !is ()` standing in for `ok` (E19). If `V` itself can be nil, use `m.hasKey(k)`. |
| `m[k] = append(m[k], v)` | `V[]? b = m[k]; if b is () { m[k] = [v]; } else { b.push(v); }`. |
| `delete(m, k)` | `_ = m.removeIfHasKey(k);`. **Never `m.remove(k)`**, which panics on a missing key (E19). |
| `make([]T, n)` for object or interface elements | `T?[]` filled to length n with `()`, or build with `push`. Writing past the end of an array whose type has no filler value panics (E16). |
| `make([]int, n)` (and other simple element types) | `int[] a = []; a.setLength(n);` on a **fresh** array, which fills with the zero value (E26). |
| `make([]T, n)` where `T` has a filler value but isn't simple (`any`, `T?`; `utils.go:224`) | The same `setLength(n)` on a fresh array, which fills with `()` (E34). Otherwise build with `push`. (Added 2026-12-01, review R-2to11-8.) |
| `interface{}` | `any`. |
| Sub-slices `s[a:b]`, `s[:b]`, `s[a:]` | `s.slice(a, b)`, `s.slice(0, b)`, `s.slice(a)`. `slice` copies where Go aliases (see the aliasing row). |
| `copy(dst, src)`, `cap(s)`, 3-argument `make`, `append(s[:k], ...)` splices | Explicit loops or `lang.array` functions (`push`, `pop`, `shift`, `slice`). `cap` has no equivalent; port the logic it guards. Record each splice. |
| Growing an array that has had `pop` or `shift` called on it | **Never with `setLength` or by writing past the end.** In 2201.14.2 both bring removed values back (E26). Grow with `push` instead. |
| Generics: `JStore[T, C]`, `JMap[K, V, C]`, `Comparator[T]` | No generics. One non-generic store over `any` with a comparator object type, plus casts at call sites (Q4, decided). Buckets are `map<any[]>` keyed by `hash.toString()`, the faster variant (E5b). |
| `container/list` (`jcollect.go:588-650`) | An array used as a stack or queue (`push`/`pop`/`shift`). |
| `sort.Slice(s, less)` (3 sites) | The `goutil.bal` helper `sortSlice(any[] s, function (any, any) returns boolean less)`, because `lang.array:sort` takes a key function, not a comparator. A typed array such as `Item[]` can be passed as `any[]`, and the comparator casts its arguments (E29). `sortSlice` is a stable merge sort, like Java's sort (D2); Go's `sort.Slice` is not stable. The only call site that is ported, `JStore.SortedSlice` from `DFA.sortedStates`, sorts unique state numbers, so the difference is not observable there. (Changed 2026-11-30, approved; review 3, R3-5.) |
| `reflect.Type` / `Class<T>` subtype tests (e.g. `getChild(ctxType, i)`, `GetTypedRuleContext`) | `typedesc<T>` parameter with `value:ensureType(x, td)` (E8). |
| Exact-type test `reflect.TypeOf(child) == childType` (`parser_rule_context.go:178`), `reflect.TypeOf(e).Name()` (`error_strategy.go:106`) | No identity test: `typeof x` is never identical to a class's type descriptor (E21). The class name is available as `(typeof x).toString()`, which gives `typedesc ExprCtx` (E29). Decided (Q20): `parser_rule_context.go:178` uses the subtype test (E8), as Java does; `error_strategy.go:106` uses the class name without the `typedesc ` prefix. Record both as deviations. |
| Go slice aliasing (`append` onto a shared backing array, re-slicing) | Ballerina arrays are reference values, `slice` copies, and `push` mutates in place (E5b). Where Go behaviour depends on aliasing, follow Java (which copies) and record the difference. |
| Go map iteration (random order) / Java `HashMap` iteration | Ballerina maps iterate in insertion order (spec; the reviewer also measured it). Where iteration order reaches the output, match Java and record the difference. |
| Go `golang.org/x/exp/slices` (only `lexer_action_executor.go:7`) | `lang.array` functions or hand-written loops. No dependency. |
| `io.Reader` input (`NewIoStream`, `input_stream.go:23`), `os.Open` (`file_stream.go`) | `io:fileReadString` for files, which also decodes malformed UTF-8 and reports read errors as Java does (E36, K43, K44). `NewIoStream` is not ported (Q21). |

### 3.6 Shared mutable state (E6, E14, E20)

- Go `sync.Mutex` / `RWMutex` (`mutex.go`) → a `lock { }` block covering the same region as the Go `Lock()`/`Unlock()` pair. Ballerina has no reader/writer lock, so readers serialize. `lock` compiles in non-isolated classes (E9), and the reviewer measured that it gives real mutual exclusion there.
- Go `sync.Once` / lazy statics (generated `staticData.once.Do(...)`) → lazy init under `lock` (E6b), or a `final` module-level initializer, which runs once before `main` (E6b).
- A `lock` may touch at most one isolated module variable, so related statics must share one record (E6b).
- Non-isolated strands interleave at yield points (E20), and `@strand {thread: "any"}` makes them run in parallel. The Go test driver (`Test.go.stg`) starts no goroutines. A Ballerina driver that mirrors it starts no strands, so the suite exercises the runtime single-threaded. Isolated code does run in parallel, and the compiler then requires every shared access to be inside `lock` (E6a).
- Isolated classes need `private` mutable fields and can't hand mutable non-isolated objects out of a `lock` (E14, and the reviewer's second error message). Making the runtime isolated is therefore a redesign of the shared caches (ATN, DFA, PredictionContextCache, static data), not a matter of adding qualifiers. Decided (Q5): the first pass is non-isolated, and isolation is a separate later phase.

### 3.7 Control flow, syntax and module initialization (E21, E18, E25, E29)

| Go | Ballerina |
|----|-----------|
| `for i := 0; i < n; i++ { }` (89 three-clause loops) | `foreach int i in 0 ..< n` when the loop counts up by 1, the loop variable isn't modified in the body, the condition is a single `i < n`, and `n` doesn't change; otherwise `int i = 0; while i < n { ...; i += 1; }`. Descending loops (`utils.go:173`) and compound conditions always use `while`. **In the `while` form, every `continue` must be preceded by the post statement (`i += 1`)**, because Go runs the post statement on `continue`. The reviewer counted 22 `continue`s in 12 three-clause loops; two of them, `tokenstream_rewriter.go:572` and `:623`, are in loops with the compound condition `j < i && j < len(rewrites)` and would loop forever without it. |
| `for i, v := range s` / `for _, v := range s` / `for i := range s` over a slice | `foreach int i in 0 ..< s.length() { T v = s[i]; ... }` / `foreach T v in s` / `foreach int i in 0 ..< s.length()`. Go evaluates `len(s)` once, and so does `0 ..< s.length()`. Where the body changes `s`, use the index form, so the elements read match Go's. A nil slice needs the narrowing in section 3.5. |
| `for k, v := range m` over a map | `foreach var [k, v] in m.entries()` (E29). Keys are strings (section 3.5), so convert back where Go uses the key as an `int`. Iteration order: see section 3.5. |
| `for _, v := range m` over a map (values only; `utils.go:226`) | `foreach T v in m` (E34 shows the same values; iteration order as above). (Added 2026-12-01, review R-2to11-8.) |
| Function-local `const` (`utils.go:279-284`) | A local `final int` with the same name. Ballerina allows `const` only at module level (E25). |
| `for cond { }` / `for { }` | `while cond { }` / `while true { }`. |
| `for ok := true; ok; ok = ... { }` (do-while shape, also in Go.stg) | `boolean ok = true; while ok { ...; ok = ...; }`. |
| `i++`, `i--` | `i += 1`, `i -= 1`. |
| `if v := f(); cond { }` | Declare `v` on the line before the `if`. If the name then clashes with another local, rename it per the shadowing rule (section 2) or wrap both in a `do { }` block (E21). |
| `switch x { case a, b: ... }` on constants | `match x { a\|b => { ... } }` (E21). |
| Expressionless `switch { case cond: }` | `if / else if / else`. |
| **`break` inside a `switch` case** | **Not `break`**: inside a `match` arm in a loop it would exit the loop (E21). Restructure so the rest of the case is skipped (an `if`/`else`, or a flag). Record each case. Go's `break` inside a loop but outside any `switch`/`select` → `break`. There are no such cases in the runtime or in Go.stg: all 20 runtime `break`s are in `for` loops and none is inside a `switch` (reviewer's grep; I confirmed the runtime part). The rule stays as a guard. |
| `fallthrough`, labelled `break`/`continue`, `goto` in the runtime | None in the runtime (reviewer's count). `goto errorExit` appears only in Go.stg (section 3.3). |
| Function values and closures (32 closures, e.g. `semantic_context.go:181`) | Ballerina anonymous functions. They capture locals by reference and can mutate them (E21), like Go closures. |
| Variadic `...T` | Rest parameter `T... xs` (E21). |
| Parallel assignment `a, b = b, a` / stack pop pairs (`tree.go:300-301`) | Sequential statements through a temporary, or `stack.pop()`. |
| `/* ... */` comments | `//` comments (section 2). |
| `func init()` and package `var` initializers | Module `function init()` and module-level variables. Ballerina's order is the same as Go's (variables first, then `init()`), so a verbatim port reproduces Go's behaviour (E18), including the Go/Java difference in K10. |
| Unused Go import | Ballerina rejects unused imports (E21): import only what the file uses. |

### 3.8 Code generation notes (for Ballerina.stg and BallerinaTarget.java)

These are not porting rules yet. They are facts to settle before writing the templates. Most come from the review's audit of Go.stg; the language facts are verified.
- Bitset constants with bit 63 set must emit `int:MIN_VALUE`-based expressions, not the literal (E17), and `~` instead of `^`.
- Generated context classes: Go has field `expr` next to method `Expr()`. After lower-casing, these collide (E7 collision rule). User rule names, labels and tokens can also be Ballerina keywords. **OPEN Q22**.
- Unused imports are errors (E21), so templates must import conditionally. Go's `var _ = fmt.Printf`-style suppression has no equivalent.
- Lexer mode constants use `iota + 1` (Go.stg:1599) → explicit values.
- Go.stg templates that are broken or Java-flavoured and must not be copied blindly (per the review): `AltBlock` `_input.LT(1)` (Go.stg:662), `ExceptionClause` (893), `AttributeDecl` init (959), `recRuleSetReturnAction` (1408), `javaTypeInitMap` (1626), and the placement of `@members` (234).
- Generated files keep `Target`'s default names (`<Grammar>Lexer.bal`, `<Grammar>Parser.bal`; `Target.java:456-460`), so the shared test infra needs no change (Q12, decided).

---

## 4. Toolchain and runner facts

- Ballerina 2201.14.2 ships with and needs **JDK 25** (here `C:\Program Files\Ballerina\dependencies\jdk-25.0.5+8-jre`). The system Java 21 can't run `bal`-built jars: `UnsupportedClassVersionError ... class file version 69.0`. A runner that uses `java -jar` must use the bundled JRE, found relative to the `bal` executable rather than a hard-coded path.
- **Never write `.bal` files with a UTF-8 BOM.** It breaks compilation; the error depends on the first token, e.g. `documentation and annotations are not allowed for 'import declaration'` or `missing function keyword`. PowerShell 5.1's `Set-Content -Encoding utf8` writes a BOM. Use the Write tool or `[IO.File]::WriteAllText(path, text, (New-Object Text.UTF8Encoding($false)))`.
- `bal new` writes `[build-options] observabilityIncluded = true` into `Ballerina.toml`, which makes builds pull in the observability packages. Leave it out of the runtime package and of test projects (Q19).
- To run a program with UTF-8 output: `java -Dstdout.encoding=UTF-8 -Dstderr.encoding=UTF-8 -jar x.jar` (E4).
- **`bal` exits 0 on compile errors** when started as a process on Windows (E33). Check builds by their output, and BallerinaRunner must detect build failures from the output (or run `bal` through `cmd /c call`), not from the exit code alone.
- Local package flow, verified: `bal pack`, then `bal push --repository=local`, and the consumer's `Ballerina.toml` declares `[[dependency]] org/name/version` with `repository = "local"`. Re-pushing the **same version** after a change is picked up by fresh consumer builds.
- Runner hooks (checked in the test infra): `RuntimeRunner.initRuntime()` (line 298) is the one-time hook for `bal pack` + `bal push --repository=local`. `runCommand` (the two overloads at lines 334-349; the call is at line 341) calls `Processor.run(command, workPath)` **without** the environment from `getExecEnvironment()`, so BallerinaRunner must call `Processor.run(cmd, dir, env)` itself where it needs environment variables, as GoRunner does.
- Timings (T1), on a 16-core machine with a warm dependency cache. The reviewer reproduced the hello-world rows (9.9 s, 4.5 s, 5.1 s, 1.1 s) but did not run the local-repository rows.

| Measurement | Time |
|-------------|------|
| Fresh hello-world project, `bal build` | 9.7 to 9.8 s |
| Rebuild with nothing changed (`UP-TO-DATE`) | 4.9 s |
| `bal run` on an up-to-date project | 5.6 s |
| `bal pack` of a synthetic 12k-line runtime (200 classes) | 9.0 s |
| Fresh consumer (850-line "generated" file) importing that runtime from the local repository | 14.3 s first, then 10.8 to 10.9 s |
| The same consumer with the runtime copied in as a submodule | 14.1 to 14.3 s |
| Running the consumer jar (bundled JRE) | 1.3 s |
| 8 fresh consumer builds in parallel | 21.7 s wall (about 2.7 s per test in throughput) |

- **Estimate for the full 362-test run**: about 12 s per test serially (11 s build plus 1.3 s run), which is about 73 minutes. At the measured 8-way throughput it is about 362 × 2.8 s ≈ **17 minutes**, against about 6 minutes for Go. This is a lower bound: the real runtime (about 15k lines of ported code) and real generated parsers (serialized ATN, many context classes, delegations per Q2) are larger than the synthetic code. The local-repository route is about 3 s per test cheaper than copying the runtime source into every test project.

---

## 5. Procedure for porting one file

0. **Bootstrap (one task, before any Go file):** create `runtime/Ballerina/Ballerina.toml` (no `observabilityIncluded`), `README.md`, `int32.bal` and `goutil.bal` (the helpers named in section 3), and an empty `stubs.bal`; make `bal build` pass; populate PORT_ORDER.md with the Go files in dependency order. `Dependencies.toml`, which `bal build` generates, is committed so builds are reproducible. Done 2026-11-30.
1. Take the next unchecked file in PORT_ORDER.md whose dependencies are all checked. One file, or one small group of related files, per task.
2. Read the whole Go file. Find the Java counterpart(s) in `runtime/Java/src/org/antlr/v4/runtime/` and read the matching classes and methods.
3. Compare them function by function, over the **whole file**. If any behaviour differs in anything observable (results, output text, error messages, order, edge cases), check section 10 first. If the difference is already decided there, apply the decision. If not, add K entries for **all** undecided differences in the file, then stop the task and report (section 7). Don't create the `.bal` file until they are decided.
4. Create `runtime/Ballerina/<same stem>.bal`. Copy the Go license header and every comment verbatim as `//` comments. Indent with 4 spaces. Save as UTF-8 without a BOM.
5. Translate top to bottom in Go declaration order, applying sections 2 and 3. Keep every function, branch, constant and error/panic message, including dead-looking code and Go's TODO comments. Don't simplify, merge or reorder.
6. Go files in one package reference each other freely, cycles included, so a file may use symbols from files not yet ported. Put the smallest **stub** that compiles in `runtime/Ballerina/stubs.bal`, never in the file being ported, so two files can't stub the same symbol twice. A function or method stub keeps the signature and has the body `panic error("not ported: <GoFile>.<Symbol>")`. A class or object-type stub declares only the fields and methods the ported code uses. Mark each stub `// STUB(<go file>)`. When the real file is ported, delete its stubs from `stubs.bal`. A stub must never be reached by a passing test. (Approved: Q10.)
7. Run `bal build` in `runtime/Ballerina` and fix every error before moving on. If a construct isn't covered by sections 2 and 3: when it occurs once, translate it as directly as possible and add a D entry; when it will recur, also propose a new rule for this file. CLAUDE.local.md allows adding new rules. Changing or removing an existing rule needs approval.
8. Add a deviation entry (section 6) for everything that is not a direct application of sections 2 and 3, and for every case a rule says to record.
9. Tick the file in PORT_ORDER.md and list the stubs it still depends on.
10. Commit only when asked, keeping code commits separate from `porting:` doc commits.
11. Once the target and runner exist, also run the runtime tests that exercise the file (see CLAUDE.local.md for single-group and single-test commands), and check the log for `Ignore` lines (Q15).

---

## 6. Recording a deviation

A deviation is anything in the Ballerina code that is not a direct, rule-following translation of the Go code: a construct the language forces us to change, a place where Java was followed over Go, a renamed symbol, an added or dropped function, a reordering, or a performance change. Add entries to section 9, numbered in sequence and never reused:

```
### D<n>: <short title>
- Go: `runtime/Go/antlr/v4/<file>.go:<line>` `<symbol>`
- Java: `runtime/Java/src/org/antlr/v4/runtime/<path>.java:<line>` `<symbol>` (or "n/a")
- Ballerina: `runtime/Ballerina/<file>.bal` `<symbol>`
- Kind: language | java-over-go | naming | added | dropped | performance
- Change: <what is different, in one or two sentences>
- Reason: <experiment ID (E#), rule, or disagreement K# / approval date>
- Behaviour impact: none | <observable effect, and which tests could see it>
```

An entry is required even when the cause is a rule in section 2 or 3 that says "record it". The rule allows the change, and the entry records where it happened.

---

## 7. When Java and Go disagree

Java is the semantic source of truth and Go is the structural template. When they disagree on behaviour, and section 10 has no decision for the case:

1. **Stop** before writing the file (section 5, step 3). Finish comparing the rest of the file first, so that all of its disagreements are reported together. Don't move on to another file.
2. Add an entry to section 10 for each:
   ```
   ### K<n>: <short title>   [status: open | decided <date>: <decision>]
   - Go: `<file>.go:<line>` <what Go does>
   - Java: `<file>.java:<line>` <what Java does>
   - Observable difference: <inputs and outputs that differ>
   - Tests that may exercise it: <descriptor groups or files, from grepping the descriptors>
   - Options: (a) follow Java, (b) follow Go, (c) other
   - Recommendation: <one option, with the reason>
   ```
3. Tell me, with the K numbers, and wait for my decision.
4. Once I decide, update the status line. If the decision departs from the Go structure, also add a D entry that references the K entry.

A difference in shape only is not a disagreement. Go's int constants standing in for a Java enum with the same values get no K entry. But wherever Go code uses such constants, check that Java's code doesn't use an enum-only operation (`name()`, `toString()`, `valueOf()`, `values()` with its bounds check, `ordinal()` order) whose result can be observed. If it does, that is a K entry in the file where the operation occurs (added 2026-12-01, from review R-atn_type 8c; first case: K30).

---

## 8. Open questions

Numbered in the order they were raised. Q1 to Q11 and Q20 to Q23 are design decisions, and Q12 to Q19 come from orientation. Decided questions move to the end.

### Open

- **Q2 (generated code only) Replacement for embedding.** Pattern 1 is decided for the runtime (below). Still to decide for generated code: (a) delegate the whole Parser surface from each generated parser, or add a `virt` field to `BaseParser` (a deviation) and pass `self.base`; likewise for generated lexers, which embed `*antlr.BaseLexer` (Go.stg:1487) and are needed first (phase 3a in PORT_ORDER.md), although `BaseLexer` already has Go's `Virt`; (b) how generated `<Rule>Context` classes avoid about 30 delegations each. Before deciding, I suggest measuring a T1-style build with a realistic generated parser. Constraints from the `virt` back-pointers (D44, D50; review R-14to21, judgment call a), whichever option is chosen: (1) embedding can be two levels deep (an alt-label context over its rule context over `BaseParserRuleContext`; a `contextSuperClass`; a user visitor over `Base<Grammar>Visitor` over `BaseParseTreeVisitor`), so the outermost constructor must be able to set the innermost `virt`; (2) an alt-label constructor must set `virt` before it calls `copyFrom`, which reparents error nodes to `virtOrSelf()`; (3) `BaseParseTreeVisitor`'s hooks (`defaultResult`, `aggregateResult`, `shouldVisitNextChild`) are called on `self`, so a derived visitor can't override them unless `virt`'s type gains them.
- **Q3b Lexer panic payload.** `LexerNoViableAltException` holds mutable objects, which an error can't carry (E3a). Options: (a) store the exception object on the lexer, `panic` a `distinct` sentinel error, `trap` it in `safeMatch`, and re-panic anything else (Go structure); (b) the reviewer's preference: return `int|LexerNoViableAltError` and propagate with `check` across the 2–3 frames from `LexerATNSimulator.Match` (a deviation; avoids catching unrelated runtime panics, and is faster per E3b-6). No recommendation yet; (a) is closer to Go.
- **Q14 `CustomDescriptors.java:153` (skip-list approval).** `AtnStatesSizeMoreThan65535` lists skipped targets in code: `{"CSharp", "Python3", "Go", "PHP", "Swift", "JavaScript", "TypeScript", "Dart"}`. This counts as a [skip] list. Ballerina is not added now. If the test fails for Ballerina, adding it needs your separate approval.
- **Q22 Generated-code names.** Field/method collisions in generated contexts (`expr` field vs `expr()` method), and grammar names that are Ballerina keywords (escaping in `BallerinaTarget`'s reserved-word set). Needs a rule before Ballerina.stg is written.

### Decided

Decided 2026-11-30 unless dated otherwise, accepting the recommendations as written.

- **Q1 Package identity.** Org `antlr`, package `antlr4`; generated code imports it as `import antlr/antlr4 as antlr;`.
- **Q2 (runtime) Replacement for embedding.** Pattern 1: composition + delegation, with a `virt` back-pointer where Go has `Virt` (section 3.2). The generated-code part stays open (above).
- **Q3a Parser error flow.** Option (c): Go's `SetError`/`HasError` structure, with `check p.errorCheck()` and `on fail` standing in for `goto errorExit`, plus a second sentinel `ParseCancellationError` that rules re-raise from `on fail error e`, so `BailErrorStrategy` unwinds with its cause as in Java. This follows Java on K3's bail path. Consequence (E28): every generated rule function returns `<Rule>Context|error` (or a narrower error type), and every rule call in Ballerina.stg uses `check`; Go's rule methods return only the context. Record it as a deviation when Ballerina.stg is written.
- **Q4 Collections without generics.** One non-generic store over `any` with comparator objects and casts at call sites; buckets are `map<any[]>` keyed by `hash.toString()` (E5b).
- **Q5 Isolation.** Port non-isolated first. Isolation is a separate later phase.
- **Q6 `distinct`.** Only for type-tested hierarchies where a structural match would be wrong (TerminalNode/ErrorNode, generated `I<Rule>Context`, and possibly the ATNState, Transition, LexerAction, SemanticContext, RecognitionException and RewriteOperation families), checked type by type for diamonds (E11), each recorded as a deviation.
- **Q7 Name clashes.** The 8 field/method pairs and `defaultATNDeserializationOptions` get a trailing underscore on the field or variable; `getChild(ctxType, i)` → `getTypedChild`; zero-argument `String()` → `toString()` (E12); the 3 `String(...)` methods with arguments → `toString(...)` with the same parameters (E30). Each rename is a naming deviation.
- **Q8 Hash values.** Java's signed 32-bit results for MurmurHash and for `31*h + x` hashes, through `int32.bal`. This decides K1 and the hash parts of K27.
- **Q9 Comments.** Go comments stay verbatim as `//` comments; no conversion to `#` docs.
- **Q10 Stubs.** The stub rule in section 5, step 6 is approved.
- **Q11 Experiment programs.** Decided 2026-11-29: keep copies in the untracked folder `runtime/Ballerina/experiments/`.
- **Q12 Shared files that hard-code Go naming.** `BallerinaTarget` keeps `Target`'s default file names, so `RuntimeRunner.java:214` and `RunOptions.java:40` need no change.
- **Q13 Escaping.** Override `appendUnicodeEscapedCodePoint` (protected, `Target.java:209-211`) and the char/string escape methods in `BallerinaTarget`; no change to `UnicodeEscapes.java` or `Target.java` (section 3.4). Overriding the string-literal method also avoids the pre-existing bug at `Target.java:181`, which passes the index `i` instead of the code point `c`.
- **Q15 Go's 8 skipped tests.** Ballerina is not added to any skip list. Any skip needs your separate approval. Skipped tests are reported as passed, so check the test log for `Ignore` lines. The 8 are: `CompositeParsers/ImportedRuleWithAction`, `ParserErrors/ExtraneousInput`, `ParserExec/ListLabelForClosureContext`, `ParseTrees/AltNum`, `ParseTrees/ExtraTokensAndAltLabels`, `Performance/DropLoopEntryBranchInLRRule_4`, `SemPredEvalParser/PredFromAltTestedInLoopBack_1`, and the custom `AtnStatesSizeMoreThan65535`. Several are probably caused by Go bugs listed in section 10 (e.g. `ExtraTokensAndAltLabels` by K15).
- **Q16 Helper file name.** `BallerinaRunner.getExtension()` returns `"bal"`, and the helper is `Test.bal.stg` (the default would produce `Test.ballerina`; `RuntimeRunner.java:29, 86`).
- **Q17 (except statistics) Go-only files.** Port `jcollect.go` (shape per Q4). Replace `golang.org/x/exp` with `lang.array` or loops. Drop `mutex.go` / `mutex_nomutex.go` and use `lock` blocks. Each is recorded as a deviation.
- **Q17 (statistics files).** Decided 2026-12-01: drop all three (`statistics.go`, `nostatistics.go`, `stats_data.go`). Go compiles them only under the `antlr.stats` build tag (`statistics.go:1`); the default build sets `collectStats = false` (`nostatistics.go:7`), so every stats block is dead code there and Java has no counterpart. Consequences, applied when each file is ported: in `jcollect.go`, every `if collectStats { ... }` block is left out, and where it has an `else` (`JPCMap.Put`, `jcollect.go:468-473`) only the `else` body is ported; the `stats *JStatRec` fields of `JStore`, `JMap`, `JPCMap`, `JPCMap2` and `VisitRecord` are left out. `CollectionSource`, `CollectionDescriptor`, `CollectionDescriptors` and the constructors' `cType`/`desc` parameters stay, because they are in `jcollect.go` and are passed by callers. In `configuration.go`, `statsTraceStacks` and `WithStatsTraceStacks` stay (public API; the field is then set but never read, as in Go's default build). `isDirectory` (`utils.go:309-328`) is dropped, because its only caller is `statistics.go:134`. The public `Statistics` variable and its methods disappear; no generated code or test uses them. Recorded as D4, with a D entry in each affected file when it is ported.
- **Q18 Per-test build time.** Accept about 17 minutes for 362 tests at 8-way parallelism as the expected cost (section 4). Mitigations: the precompiled runtime in the local repository, small generated parsers (Q2), and `bal build --offline` (to be measured).
- **Q19 Runner details.** BallerinaRunner runs programs with `-Dstdout.encoding=UTF-8 -Dstderr.encoding=UTF-8` on the bundled JDK 25, located relative to `bal`; doesn't set `observabilityIncluded` in test projects; calls `Processor.run` with an environment where needed; and uses `initRuntime()` to pack and push the runtime (section 4).
- **Q20 Exact-type tests.** `parser_rule_context.go:178` uses the subtype test from E8 (`value:ensureType` with a `typedesc`), matching Java's `isInstance`; record it as a deviation from Go. `error_strategy.go:106` uses `(typeof e).toString()` with the `typedesc ` prefix removed (E29), after checking the format for a class in another module, unless the K25 decision removes that line. (Format checked in E32: inside a package the name carries the module prefix, `typedesc antlr4:InputMisMatchException`; Java's `getClass().getName()` gives the Java package instead, so the printed name will differ either way. Decide the exact text when `error_strategy.go` is ported.)
- **Q21 `NewIoStream(io.Reader)`.** Decided 2026-12-01, from review PORTING_REVIEW_Q21.md: drop it, with a `dropped` D entry when `input_stream.go` is ported. Nothing calls it (runtime, Go.stg, test driver). Ballerina's file, HTTP and stdin APIs already give a `string` for `newInputStream`; a byte-stream version would need a lossy UTF-8 decoder used only by it, and `io:ReadableCharacterChannel` corrupts non-BMP characters split across reads (per the review). A `stream<byte[], error?>` constructor can be added later without breaking anything.
- **Q23 Pre-deciding obvious Go bugs.** Decide K1 to K27 in one batch up front, rather than stopping file by file.

---

## 9. Deviation log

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
- Go: `runtime/Go/antlr/v4/prediction_context.go:121-123` `Equals`; `runtime/Go/antlr/v4/prediction_context_cache.go:27-29` `add`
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
- Reason: E40 (section 3.5 rules), section 3.2 exception approved 2026-12-03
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
- Reason: E40, section 3.2 exception (approved 2026-12-03, D98)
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
- Go: `runtime/Go/antlr/v4/dfa_state.go:46-91, 96-104` `DFAState`, `NewDFAState`, `GetAltSet`
- Java: n/a
- Ballerina: `runtime/Ballerina/dfa_state.bal` `DFAState`
- Kind: language
- Change: No `*Collectable`, since `DFA`, which `IATNSimulator`'s methods name, holds `DFAState` fields; `hash` and `'equals` make it a `Collectable` by its members. `configs`, a pointer that `NewDFAState` always sets, is a non-optional `ATNConfigSet` initialised with `new` (as `JPCMap.store`, D60), so `GetAltSet`'s `d.configs != nil` test is dropped with a comment. `edges` stays `DFAState?[]?`, since Go tests it for nil; `setIthEdge` writes through a local, and an index past the end lengthens the array (E16) where Go panics, as in D88; Go's callers only write within the length they made.
- Reason: E40, section 3.2 exception (D98); section 3.5 (nil)
- Behaviour impact: none

### D113: DFAState.String and PredPrediction.String become toString
- Go: `runtime/Go/antlr/v4/dfa_state.go:22, 136` `(*PredPrediction).String`, `(*DFAState).String`
- Java: n/a
- Ballerina: `runtime/Ballerina/dfa_state.bal` `PredPrediction.toString`, `DFAState.toString`
- Kind: naming
- Change: Renamed per Q7; `fmt.Sprintf("%d:%s%s", ...)` becomes concatenation, and `fmt.Sprint(p.pred)` becomes `sprint`, since the predicate may be nil.
- Reason: Q7, E12, section 3.4
- Behaviour impact: none

### D114: a DFA state's predicates print as Java's list
- Go: `runtime/Go/antlr/v4/dfa_state.go:139-141` `"=>" + fmt.Sprint(d.predicates)`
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
- Change: The `VisitRecord` and the call to `getCachedBasePredictionContext` sit inside a `lock { }` statement (`// K68`). Java locks the cache object; the `lock` statement is one lock for all callers, so simulators with different caches also wait for each other. Go's `getCachedContext` also never releases its `VisitRecord` to the pool; that is kept.
- Reason: K68 (decided 2026-12-03), section 3.6
- Behaviour impact: none in the single-threaded test driver; concurrent recognizers sharing a cache are safe, as in Java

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
- Behaviour impact: the analysis returns to a rule call's follow state once, as in Java; Go returned twice, which repeated work and could follow rule transitions the first visit skipped. No difference in the resulting sets is known. Checked in D120's test.

### D119: LL1Analyzer's deferred calls and its state parameters
- Go: `runtime/Go/antlr/v4/ll1_analyzer.go:158-163, 211-213` (two `defer func() {...}()`); `look1`, `look2` parameters `s ATNState`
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
- Change: On a hand-built ATN of three rules (an optional token, a call to a nullable rule whose stop state leads back to the follow state, a recursive rule, a wildcard, a not-set and a predicate), checks of `look` without a context, with a stop state, with a context and with the root context, of `getDecisionLookahead` (including a predicate target and `()`), and of `ATN.nextTokens` and `getExpectedTokens` with the real analyzer (deferred from D89), against Java's `LL1Analyzer` and `ATN`.
- Reason: D118 departs from Go, and the analyzer gives the expected-token sets that error messages print
- Behaviour impact: none (not part of the built package)

### D121: DFA.String(literalNames, symbolicNames) becomes toString; typed results
- Go: `runtime/Go/antlr/v4/dfa.go:161, 120-157` `(*DFA).String`, `Len`, `Get`, `Put`, `sortedStates`
- Java: n/a
- Ballerina: `runtime/Ballerina/dfa.bal` `DFA.toString`, `len`, `get`, `put`, `sortedStates`
- Kind: naming
- Change: `String(literalNames, symbolicNames)` becomes `toString` with the same parameters (Q7, E30). `Get` and `Put` cast the `JStore`'s `any` results to `DFAState?`, and `sortedStates` copies the sorted `any[]` into a `DFAState[]` with a cast per element (D60).
- Reason: Q7, E30, Q4
- Behaviour impact: none

### D122: precedence start-state messages
- Go: `runtime/Go/antlr/v4/dfa.go:58, 75`
- Java: `runtime/Java/src/org/antlr/v4/runtime/dfa/DFA.java` `getPrecedenceStartState`, `setPrecedenceStartState`
- Ballerina: `runtime/Ballerina/dfa.bal` `getPrecedenceStartState`, `setPrecedenceStartState`
- Kind: java-over-go
- Change: Both panics carry Java's message, `Only precedence DFAs may contain a precedence start state.` (`// K74`).
- Reason: K74 (decided 2026-12-03)
- Behaviour impact: none through the runtime (K74). Checked in D124's test.

### D123: setPrecedenceStartState locks and grows the edges by copying
- Go: `runtime/Go/antlr/v4/dfa.go:82-91` `(*DFA).setPrecedenceStartState`
- Java: `runtime/Java/src/org/antlr/v4/runtime/dfa/DFA.java` `setPrecedenceStartState` (`synchronized (s0)`, `Arrays.copyOf`)
- Ballerina: `runtime/Ballerina/dfa.bal` `DFA.setPrecedenceStartState`
- Kind: java-over-go
- Change: The growth and the write sit inside a `lock { }` statement (`// K75`; one lock for all DFAs, where Java locks each `s0`). Go's `append(s0.getEdges(), make([]*DFAState, n)...)` becomes a copy of the edges (nil counts as empty) lengthened with `setLength` on the fresh copy, which fills with `()` (E26 does not apply to a fresh array), as Java's `Arrays.copyOf` does.
- Reason: K75 (decided 2026-12-03), section 3.5 (splices are recorded), section 3.6
- Behaviour impact: none in the single-threaded test driver; parsers sharing a DFA are safe, as in Java. Checked in D124's test.

### D124: tests/dfa_test.bal
- Go: n/a
- Java: `runtime/Ballerina/experiments/ref/DfaCheck.java` (local only) printed the expected values
- Ballerina: `runtime/Ballerina/tests/dfa_test.bal`
- Kind: added
- Change: Checks of a precedence DFA's start state and its per-precedence start states (growing, negative precedence, missing entries), a plain DFA's panics (K74) and empty text, `len`, `get`, `put` and `sortedStates`, against Java's `DFA`, plus Go's `setPrecedenceDfa` (K73). The text of a DFA with states comes with `dfa_serializer.go` (file 31).
- Reason: D122 and D123 depart from Go
- Behaviour impact: none (not part of the built package)

---

## 10. Disagreement log

Candidates. K1 to K9 come from orientation (mostly Go TODO comments). K10 and later come from the review. "Verified" means I read both the Go and Java code during review triage; the rest are as reported and still to be checked when their file is ported. Each candidate becomes a full entry (section 7 format) when it is decided.

**Batch decision, 2026-11-30 (Q23):** follow Java for every real difference in K1 to K27; K6 and K9 are closed. When a file is ported, re-check its entries against the Go and Java code. If one turns out not to be a real difference, record that and close it. Every place where following Java departs from the Go structure gets a java-over-go D entry that cites the K number. Differences found later (K28 onwards) still go through section 7. Two entries are larger than a line-level fix: K16/K17 add fields and logic that Go lacks, and K19 ports Java's IntervalSet algorithms rather than Go's.

- **K1** MurmurHash result: Go returns `int(uint32)`, which is never negative; Java returns a signed `int`. Go `utils.go:278-307`, Java `misc/MurmurHash.java`. Measured in E1. [status: decided 2026-11-30: follow Java (Q8)]
- **K2** `BaseParserRuleContext.GetChild(i)` (`parser_rule_context.go:163`): Go checks only `len(prc.children) >= i`, so both `i == len` and negative `i` index out of range; Java checks `i >= 0 && i < size` (`ParserRuleContext.java:207-209`). [status: decided 2026-11-30: follow Java]
- **K3** Parser error flow and bail (verified): Go stores the error with `SetError` and checks `HasError`; Java throws `RecognitionException`. In Go's bail path, `BailErrorStrategy.Recover` sets a fresh `ParseCancellationException` without the cause (`error_strategy.go:689`). The generated `errorExit` then calls `ReportError` with it (Go.stg:427). That reaches the `default:` branch (`error_strategy.go:105-108`), which calls `GetMessage()`, and that **panics "implement me"** (`errors.go:242-247`). Go.stg:429's `p.SetError(nil)` would also swallow the cancellation. The reviewer also reports that `BaseParser.MatchWildcard` (`parser.go:191-196`) lacks the `HasError` check. Java wraps the cause and unwinds. [status: decided 2026-11-30 for the bail path: follow Java, through the `ParseCancellationError` sentinel (Q3a, option (c)). The `MatchWildcard` item: decided 2026-11-30: follow Java.]
- **K4** `LexerActionExecutorappend` (`lexer_action_executor.go:45`, "does not match the Java code"): Go appends to the caller's slice, which can overwrite a shared backing array when `cap > len`; Java copies. The reviewer confirms. [status: decided 2026-11-30: follow Java]
- **K5** `PredictionModegetSingleViableAlt` (`prediction_mode.go:523-536`; the TODO is at line 522), verified: equivalent to Java for every non-empty list of non-empty alt sets. For an empty list, Go returns `ATNInvalidAltNumber` (0) and Java returns -1 (`PredictionMode.java:588-598`). The second reviewer found that every internal caller passes a non-empty list, so the difference is reachable only through direct calls. [status: decided 2026-11-30: follow Java (-1)]
- **K6** `prediction_context.go:35` "meant to be atomics" (verified): `BasePredictionContextglobalNodeCount`/`BasePredictionContextid` are unused in Go. Java's `id` is used only in `toDOTString()`, which Go lacks. No behavioural difference. [status: closed 2026-11-30: no difference]
- **K7** `BaseATNState.AddTransition` (`atn_state.go:156-160`), verified: Go writes its "both epsilon and non-epsilon transitions" warning to **`os.Stdin`**, where Java writes to stderr (`ATNState.java:166`), and Go has commented out Java's duplicate-transition check. [status: decided 2026-11-30: follow Java]
- **K8** `error_strategy.go:465-470`: Go looks only at literal names, so a missing token with only a symbolic name prints `<missing >` (or `<missing undefined>` past the end); Java uses `getVocabulary().getDisplayName(t)` (`DefaultErrorStrategy.java:592`). [status: decided 2026-11-30: follow Java]
- **K9** `LexerActionExecutor` hash (`lexer_action_executor.go:149`), verified: Java also computes the hash in the constructor (`LexerActionExecutor.java:41-50`). Go's TODO comment is mistaken. No difference. [status: closed 2026-11-30: no difference]
- **K10** Empty prediction context hash (verified): Go's `BasePredictionContextEMPTY.cachedHash` is computed by a package variable initializer that runs before `init()` sets `_emptyPredictionContextHash`, so it is 0 (`prediction_context_cache.go:3`, `prediction_context.go:14`). Java's is `MurmurHash.finish(MurmurHash.initialize(1), 0)` (`PredictionContext.java:103`). A verbatim Ballerina port reproduces Go's 0 (E18). [status: decided 2026-11-30: follow Java]
- **K11** `ATNConfig.LEquals` (`atn_config.go:314-325`), verified: returns `true` when both `lexerActionExecutor`s are nil **without** comparing state, alt, context or semantic context; Java checks them (`LexerATNConfig.java:99-103`). [status: decided 2026-11-30: follow Java]
- **K12** `LexerIndexedCustomAction.equals` (`lexer_action.go:443`) is lower-case, so it doesn't override `Equals`. [status: decided 2026-11-30: follow Java]
- **K13** `LexerIndexedCustomAction.isPositionDependent` shadows the embedded field (`lexer_action.go:401-427`). [status: decided 2026-11-30: follow Java]
- **K14** `NoViableAltException` shadows `offendingToken`/`ctx` (`errors.go:127-134`), so `GetOffendingToken()` returns nil. [status: decided 2026-11-30: follow Java]
- **K15** `BaseParserRuleContext.CopyFrom` (`parser_rule_context.go:85-92`), verified: sets `children = nil`, where Java copies error-node children (`ParserRuleContext.java:95-112`). The reviewer links this to the `ParseTrees/ExtraTokensAndAltLabels` skip. [status: decided 2026-11-30: follow Java]
- **K16** `DefaultErrorStrategy` lacks `nextTokensContext`/`nextTokensState` (`error_strategy.go:26-30, 198-201, 365`), so expected-token sets after nullable subrules differ. [status: decided 2026-11-30: follow Java]
- **K17** `BaseParser` lacks `matchedEOF` (`parser.go:150-152, 463-475`), so `ctx.GetStop()` differs on rules ending in EOF. [status: decided 2026-11-30: follow Java]
- **K18** `GetSourceInterval()` differs when `stop` is nil or `stop < start` (`parser_rule_context.go:310-316`). [status: decided 2026-11-30: follow Java]
- **K19** `IntervalSet`: `addInterval` merges at most one neighbour, `removeRange` inserts splits out of order, `removeOne` mutates a copy, `StringVerbose` tests `== nil` instead of empty, `toCharString` prepends empty strings, and `elementName` lacks a fallback (`interval_set.go:91-126, 169-197, 199-225, 231-242, 248-280, 318-330`). I verified the `removeOne` item: line 218 assigns `ki.Start` on a copy of the `Interval`, so the write is lost (see the `Interval` row in section 3.5). [status: decided 2026-11-30: follow Java]
- **K20** `SemanticContext`: `filterPrecedencePredicates` doesn't remove elements, `AND`/`OR` `Equals` lack length checks, and their `String()` slices `s[0:3]` instead of `s[3:]` (`semantic_context.go:178-189, 240-254, 324-336, 390-403, 452-464`). [status: decided 2026-11-30: follow Java]
- **K21** `CommonTokenStream`, verified: `NextTokenOnChannel` ignores its `channel` parameter (it is `_`) and uses `c.channel` (`common_token_stream.go:207-227`). `GetTokens` loops `i < stop`, so it excludes `stop` (line 162); Java loops `i <= stop` (`BufferedTokenStream.java:288`). `previousTokenOnChannel` has no `Sync`/EOF handling (lines 232-238); Java's syncs and stops at EOF (`BufferedTokenStream.java:342-359`). `Reset` (lines 69-73) clears `tokens` and `fetchedEOF` before `Seek(0)`, discarding the buffered tokens, while Java's `reset()` only calls `seek(0)` (`BufferedTokenStream.java:100-102`). Correction: the review said `Reset` doesn't reset `index`, but `Seek(0)` does set it. [status: decided 2026-11-30: follow Java]
- **K22** `TokenStreamRewriter`: `reduceToSingleOperationPerIndex` misses `InsertAfterOp` inside a replace, and `""` is conflated with null (`tokenstream_rewriter.go:549-578`). [status: decided 2026-11-30: follow Java]
- **K23** `BaseLexer`: `notifyListeners` doesn't escape `\n`/`\r`/`\t`; `safeMatch` swallows non-RecognitionException panics; `GetSourceName` returns the grammar file name; and `""` vs null for token text (`lexer.go:150-152, 166-178, 349, 382-389`). [status: decided 2026-11-30: follow Java]
- **K24** `TreesGetNodeText` bypasses `GetAltNumber()` overrides (`trees.go:46-53`). Per the second reviewer, generated contexts override `GetRuleContext()` to return themselves (Go.stg:1269, 1366), so this affects only hand-written subclasses that override `GetAltNumber()` without `GetRuleContext()`. [status: decided 2026-11-30: follow Java]
- **K25** Display strings: `DFASerializer.getEdgeLabel` and `ParserATNSimulator.GetTokenName` don't check for empty literal names; `LexerNoViableAltException.String()`; `LexerTypeAction.String()` prints `actionType(N)` where Java prints `type(N)`; `ArrayPredictionContext.String()` prints "nil"; `ReportError`'s `default:` branch prints to stdout (`dfa_serializer.go:71-81`, `parser_atn_simulator.go:1466-1480`, `errors.go:119-125`, `lexer_action.go:147`, `prediction_context.go:259-263`, `error_strategy.go:106`). [status: decided 2026-11-30: follow Java]
- **K26** `InputStream`: `GetSourceName` hard-codes "Obtained from string", and `GetTextFromTokens` uses token indexes as char indexes (`input_stream.go:136-152`). Correction (verified): the review's third item, that `GetText` doesn't guard `stop < start`, is not a difference. `GetText` (lines 125-134) is a direct port of `ANTLRInputStream.getText` (`ANTLRInputStream.java:206-216`): both return `""` when `stop == start - 1` and fail when `stop < start - 1`. [status: decided 2026-11-30: follow Java]
- **K27** Collections and visitors, verified in part: `JMap.Put` returns the existing value without overwriting it (`jcollect.go:300-315`), while Java's `HashMap.put` overwrites. `ATNConfigSet.hashCodeConfigs` uses 64-bit `31*h + x` (`atn_config_set.go:228-234`), and so does `ATNConfigComparator.Hash1` (`comparators.go:78-85`; three steps, so no 64-bit overflow, but a different value from Java's; Q8). `JMap.Clear` replaces the store without resetting `len` (`jcollect.go:395-397`). The reviewer also reports that `BaseParseTreeVisitor.VisitChildren` is a no-op (`tree.go:62`). [status: decided 2026-11-30: follow Java (hash items through Q8)]

Found during the third review's triage, 2026-11-30. These go through section 7 when their file is ported.

- **K28** `TreesGetNodeText` without rule names (`trees.go:63-69`), verified: when `ruleNames` is nil and the payload is not a `Token`, Go returns `fmt.Sprint(t.GetPayload())`. For a rule context that is a struct dump, because Go's `RuleContext` has only `String(ruleNames, stop)` with arguments. Java returns `t.getPayload().toString()` (`tree/Trees.java:92-97`), and `RuleContext.toString()` is `toString(null, null)` (`RuleContext.java:205-207`), which prints the invoking-state list (`[...]`). Observable only when a tree is printed without a recognizer or rule names; no descriptor is known to do that (to be grepped). Recommendation: follow Java (call `toString((), ())`, with nil rule names as in Java, not an empty list). [status: open]
- **K29** Lexer error display of one character (`lexer.go:391-403`), verified: Go's `getErrorDisplayForChar(c rune)` returns `string(c)`, which is correct for any code point. Java's `getErrorDisplay(int c)` starts from `String.valueOf((char)c)` (`Lexer.java:375-376`), which truncates a code point above U+FFFF to 16 bits. Java's `getErrorDisplay(String)` iterates UTF-16 chars, so whole strings come out right. In Go, nothing calls either function. In Java, `getErrorDisplay(String)` (called by `notifyListeners`) calls `getErrorDisplay(int)` once per UTF-16 char, so surrogate pairs come out right (its escaping is K23); a truncated result is possible only through the public `getCharErrorDisplay`, which no runtime code or test calls. Recommendation: decide when `lexer.go` is ported. A Ballerina string can't hold Java's truncated result if it is a lone surrogate, so following Java exactly may be impossible. [status: open]

Found in the review of `atn_type.bal` (PORTING_REVIEW_atn_type.md), 2026-12-01. Goes through section 7 when `atn_deserializer.go` is ported.

- **K30** Grammar type out of range (`atn_deserializer.go:86-90`), verified: Go's `readATN` passes any `int` to `NewATN` as the grammar type. Java's `ATNType.values()[data[p++]]` (`ATNDeserializer.java:59`) throws `ArrayIndexOutOfBoundsException` for a value other than 0 or 1. Observable only with a corrupt or hand-made serialized ATN; the tool never generates one, and no descriptor is known to supply one. Recommendation: follow Java (fail on a value outside `ATNTypeLexer..ATNTypeParser`); decide the panic message when the file is ported. [status: open]

Found while porting `atn_deserialization_options.go` (file 3), 2026-12-01, all verified. In Go, nothing outside the file calls the constructors or setters: `NewATNDeserializer(nil)` uses `&defaultATNDeserializationOptions` directly (`atn_deserializer.go:32`), and the only `NewATNDeserializationOptions(nil)` call is commented out (`parser.go:337`, Go's unported `getATNWithBypassAlts`). No descriptor or Go.stg template uses them, so all four are observable only through direct API use (or through `parser.go` if Java's `getATNWithBypassAlts` is ported there).

- **K31** Options built from nothing (`atn_deserialization_options.go:55-62`): `NewATNDeserializationOptions(nil)` returns all fields `false`, so `verifyATN` is false. Java's `new ATNDeserializationOptions()` sets `verifyATN = true` (`ATNDeserializationOptions.java:24-27`), and Java's `Parser.getATNWithBypassAlts` relies on it (`Parser.java:454`). Options: (a) follow Java (set `verifyATN = true` when `other` is nil), (b) follow Go. Recommendation: (a). [status: decided 2026-12-01: follow Java]
- **K32** Default options (`atn_deserialization_options.go:51-53`): `DefaultATNDeserializationOptions()` returns a fresh, mutable copy. Java's `getDefaultOptions()` returns the shared, read-only instance (`ATNDeserializationOptions.java:35-37`), so a setter on it throws. Options: (a) follow Java (return `defaultATNDeserializationOptions_` itself), (b) follow Go. Recommendation: (a). [status: decided 2026-12-01: follow Java]
- **K33** Making options read-only (`atn_deserialization_options.go:21-26`): Go's `SetReadOnly(b)` panics whenever the object is already read-only, including `SetReadOnly(true)` on a read-only object, and can set `false` on a mutable one. Java has only `makeReadOnly()` (`ATNDeserializationOptions.java:43-45`), which never throws, and nothing can make the object mutable again. Options: (a) follow Java inside Go's signature: `setReadOnly(true)` always succeeds, `setReadOnly(false)` panics if the object is read-only (Java can't undo it either) and is a no-op otherwise; (b) follow Go. Recommendation: (a). [status: decided 2026-12-01: follow Java]
- **K34** Read-only error (`atn_deserialization_options.go:23, 34, 45`): Go panics with `cannot mutate read only ATNDeserializationOptions`; Java throws `IllegalStateException("The object is read only.")` (`ATNDeserializationOptions.java:65-69`). Options: (a) follow Java's message, (b) keep Go's. Recommendation: (a), for consistency with the Q23 batch; the message is never printed by any test. [status: decided 2026-12-01: follow Java]

Found while porting `configuration.go` (file 4), 2026-12-01. Goes through section 7 when `parser_atn_simulator.go` is ported.

- **K35** Turning off the left-recursion loop-entry optimization, verified: Java reads the environment variable `TURN_OFF_LR_LOOP_ENTRY_BRANCH_OPT` once (`ParserATNSimulator.java:257`) and `canDropLoopEntryEdgeInLeftRecursiveRule` returns false when it is `true` (line 1667). Go has no environment check: the switch is `runtimeConfig.lRLoopEntryBranchOpt` (`configuration.go:16-18`, default on, matching Java's default), set only through `WithLRLoopEntryBranchOpt`. Observable only when the variable is set; the test infra doesn't set it. The optimization is meant to drop only redundant work, so results should match either way, but that is unverified. Options: (a) follow Java (also read the variable, through `os:getEnv`, when initializing `lRLoopEntryBranchOpt`), (b) follow Go. Recommendation: decide when `parser_atn_simulator.go` is ported; (a) changes `configuration.bal`'s initializer and adds an `os` import. [status: open]

Found while porting `utils.go` (file 5), 2026-12-01, both verified. Neither can be reached through the runtime's own callers.

- **K36** Smallest alt of an empty BitSet (`utils.go:133-141`): Go's `minValue()` returns `2147483647` for an empty set; Java's callers use `BitSet.nextSetBit(0)`, which returns -1 (e.g. `ParserATNSimulator.java:467, 502, 508, 586, 617`, `PredictionMode.java:504, 591, 597`). Every Go caller passes a non-empty set: after a `length() == 1` check (`parser_atn_simulator.go:265, 294-302`, `prediction_mode.go:453`), or a conflict set or unique-alt set that has at least one member (`parser_atn_simulator.go:383, 411`, `prediction_mode.go:528`, see K5). Options: (a) follow Java (return -1), (b) follow Go. Recommendation: (a), consistent with K5. [status: decided 2026-12-01: follow Java]
- **K37** Popping an empty IntStack (`utils.go:38-46`): Go returns `(0, ErrEmptyStack)`; Java's `IntegerStack.pop()` throws `IndexOutOfBoundsException` (through `IntegerList.removeAt(-1)`, whose `get(-1)` checks the index, `IntegerList.java:90-93, 118-124`). Go's callers either check for an empty stack first and panic themselves (`lexer.go:269`, like Java's `EmptyStackException` at `Lexer.java:192`), or pop the precedence stack, which generated code keeps balanced (`parser.go`). Options: (a) follow Java (panic instead of returning the error, changing the signature to `int`), (b) keep Go's API (`int|error` with `ErrEmptyStack`), since IntStack is Go's own type and no caller can see the difference. Recommendation: (b), and close it as no observable difference. [status: closed 2026-12-01: no observable difference; Go's API kept]

Found while porting `interval_set.go` (file 6), 2026-12-01, all verified. K19 already decides the algorithm items (follow Java); these are the differences it doesn't list.

- **K38** Braces around a printed set (`interval_set.go:275-279, 297-301`): `toCharString` and `toIndexString` add `{...}` when there is more than one **interval**; Java's `toString(boolean)` adds them when there is more than one **element** (`this.size()>1`, `IntervalSet.java` `toString(boolean elemAreChar)`). A set holding one range prints `1..5` in Go and `{1..5}` in Java. `toTokenString` counts elements, like Java, so the expected-token messages in tests (`Go.test.stg:84`, `error_strategy.go:245, 281, 304`) are unaffected. Reached through `IntervalSet.String()`, i.e. debug output and direct API use. Options: (a) follow Java (count elements with `length()`), (b) follow Go. Recommendation: (a). [status: decided 2026-12-01: follow Java]
- **K39** Read-only interval sets (`interval_set.go:45-59`): Go has the `readOnly` field and `atn.go:89` sets it on the cached `NextTokensNoContext` set, but no method checks it, so a mutation silently changes the cached set. Java's `add`, `remove` and `clear` throw `IllegalStateException("can't alter readonly IntervalSet")` (`IntervalSet.java` `add(int)`, `add(Interval)`, `remove(int)`, `clear`). No Go caller is known to mutate a read-only set (`atn.go:150-170` and `error_strategy.go:623` work on fresh copies), so the check should never fire. Options: (a) follow Java (panic with Java's message in `addInterval`, `removeOne` and `removeRange`, which covers `addOne`, `addRange`, `addSet` and `complement`'s result), (b) follow Go. Recommendation: (a). [status: decided 2026-12-01: follow Java]
- **K40** `Interval` display and length (`interval_set.go:30-42`): Go's `Interval` is half-open `[Start, Stop)` inside `IntervalSet`, so `String()` prints `Start..Stop-1`, or just `Start` for one element, and `Length()` is `Stop-Start`. Java's `Interval` is closed `[a, b]`: `toString()` always prints `a..b`, and `length()` is `b-a+1`, or 0 when `b<a`. Go also builds closed intervals for source and text ranges (`parser_rule_context.go:315`, `common_token_stream.go:332`) and half-open ones elsewhere (`parser_atn_simulator.go:1629`), but no Go code prints an `Interval` or calls `Length()` outside `interval_set.go`. Options: (a) follow Java's text and length, which would break `IntervalSet`, since it relies on the half-open meaning; (b) keep Go's methods. Recommendation: (b), and close it as a difference in representation only. [status: closed 2026-12-01: representation only; Go's methods kept]

Found while porting `token.go` (file 9), 2026-12-01, verified.

- **K41** Token text: empty vs unset (`token.go:107-120, 142-150, 206-212`): Go uses `""` to mean "no text set", so `GetText()` ignores text explicitly set to `""` and reads the input instead; `String()` prints `<no text>` for any empty text; `clone()` copies the computed `GetText()`. Java's `CommonToken` uses null: `getText()` returns a set `""` as is, `toString()` prints `<no text>` only when `getText()` is null (no text set and no input stream) and `''` for empty text, and the copy constructor copies the `text` field itself (`CommonToken.java` `getText`, `toString(Recognizer)`, `CommonToken(Token)`). This is the token side of K23's `""`-vs-null item, and it includes the factory between them (`common_token_factory.go:9, 36, 42`, recorded as D34): unless the token keeps the distinction, a lexer that sets `""` as text (K23 decided: follow Java) still gets Go's result. No descriptor sets token text. Options: (a) follow Java: the field becomes `string?` with `()` for null; `getText()` returns a set text even if `""`, and returns `""` where Java returns null (the Go API returns `string`); `toString()` prints `<no text>` only when no text is set and there is no input stream; `clone()` copies the field; (b) follow Go. Recommendation: (a). [status: decided 2026-12-01: follow Java]

Found by review R-2to11-7 of files 2 to 11, 2026-12-01, verified.

- **K42** Complement of an inverted range (`interval_set.go:138-145`): for `start > stop`, Go's `complement(start, stop)` returns an empty `IntervalSet`. Java's `complement(int, int)` calls `complement(IntervalSet.of(min, max))` (`IntervalSet.java:185-187`), whose vocabulary is then empty, so it returns **null**. The only runtime caller (`ll1_analyzer.go:199`; Java `LL1Analyzer.java:196-197`) passes the result straight to `addSet`/`addAll`, which treats null and an empty set alike, so the difference is visible only through direct API use. Options: (a) follow Java (return `IntervalSet?` with `()`, changing Go's signature and every caller), (b) keep Go's empty set. Recommendation: (b), and close it as no observable difference, like K37. [status: closed 2026-12-01: no observable difference; Go's empty set kept]

Found by the Q21 review (PORTING_REVIEW_Q21.md), 2026-12-01, verified (E36). Both apply to `file_stream.go` (file 13); `NewIoStream` is dropped (Q21).

- **K43** Malformed UTF-8 in the input (`file_stream.go:51-57`, `input_stream.go:36-42`): Go reads with `bufio.ReadRune`, which gives one U+FFFD per invalid byte: 2 for a truncated 3-byte sequence (`E2 82`), 3 for a truncated 4-byte one (`F0 9F 98`), and 3 for an encoded surrogate (`ED A0 80`). Java's `CharStreams` decodes with `CodingErrorAction.REPLACE`, giving one U+FFFD for each of those (`CharStreams.java` `fromChannel`). Token start/stop indexes and token text after such input differ. No descriptor feeds invalid UTF-8. Options: (a) follow Java, which `io:fileReadString` does with no extra code (E36); (b) follow Go, which needs a hand-written per-byte decoder. Recommendation: (a). [status: decided 2026-12-01: follow Java]
- **K44** Read error part-way through the input (`file_stream.go:53-55`, `input_stream.go:38-40`): Go breaks out of the read loop on any error and returns the text read so far with no error (`NewFileStream` reports only `os.Open` and `Stat` failures). Java's `CharStreams.fromFileName` / `fromStream` throw `IOException`. Options: (a) follow Java: `newFileStream` returns the `io:Error` from `io:fileReadString`, which it must return anyway for a missing file (Go's signature already has an `error` result); (b) follow Go (return the partial text), which `io:fileReadString` can't do. Recommendation: (a). [status: decided 2026-12-01: follow Java]

Found while porting `tree.go` (file 14), 2026-12-01, both verified.

- **K45** How the visitor follows Java (K27's `VisitChildren` item) (`tree.go:57-64`): K27 decided to follow Java's `AbstractParseTreeVisitor.visitChildren`, which visits each child with `c.accept(this)` and combines the results through three overridable hooks, `defaultResult()` (null), `aggregateResult(aggregate, next)` (returns `next`) and `shouldVisitNextChild(node, current)` (true). Following it needs a mechanism Go lacks: `this` in Java is the most-derived visitor, but under Pattern 1 the base visitor's `self` is the base, so `c.accept(self)` would reach the generated `Accept`'s `default:` branch (Go.stg:1388-1397) instead of the user's `Visit<Rule>`. Go's `Visit` (`tree.go:61`, `tree.Accept(v)` with the embedded base) already has that bug, so in Go a user visitor's inherited `Visit` never reaches its own methods; Java's `visit` does. Neither the runtime, Go.stg's test templates nor any descriptor uses a visitor (the only descriptor that mentions one, `ParserExec/ListLabelForClosureContext`, does so in its notes), so no test can see this. Options: (a) follow Java: add a `virt` field to `BaseParseTreeVisitor` (`ParseTreeVisitor?`, used when set, else `self`), like `BaseLexer`'s `Virt`, so `visit` and `visitChildren` dispatch to the most-derived visitor; port Java's `visitChildren` loop and its three hooks as public methods with Java's default bodies, called on `self` (whether user visitors can override them is decided with Q2, together with who sets `virt`); (b) follow Java's `visitChildren` loop and `virt`, but leave out the hooks (inline their default bodies); (c) keep Go's no-op `VisitChildren` and Go's `Visit`, and reopen K27's item until Q2. Recommendation: (a). [status: decided 2026-12-01: option (a)]
- **K46** `TerminalNodeImpl.SetParent(nil)` (`tree.go:139-141`): Go's `tree.(RuleContext)` panics on a nil `Tree`; Java's `setParent(null)` sets the parent to null (`TerminalNodeImpl.java` `setParent`). No runtime code or Go.stg template calls `SetParent` on a terminal node: `AddTokenNode` and `AddErrorNode` set the field directly (`parser_rule_context.go:151, 159`), so the difference is reachable only through direct API use. Options: (a) follow Java: set `()` for a nil argument, else cast, which is the shape of Go's own `BaseParserRuleContext.SetParent` (`parser_rule_context.go:357-363`); (b) keep Go's panic. Recommendation: (a). [status: decided 2026-12-01: follow Java]

Found while porting `parser_rule_context.go` (file 16), 2026-12-01, all verified.

- **K47** Which object a context hands out as "itself" (`parser_rule_context.go:151, 159, 191, 195, 199, 255, 326`): `AddTokenNode` and `AddErrorNode` set the new node's parent to `prc`, and `ToStringTree`, `GetRuleContext`, `Accept`, `GetPayload` and `String` pass or return `prc`. In Go `prc` is the embedded `*BaseParserRuleContext`, not the generated `<Rule>Context` that embeds it; Java's `this` is the generated context. Go compensates in three ways: generated contexts override `GetRuleContext` and `Accept` (Go.stg:1269, 1366, 1389), and the test driver compares parent and context by raw struct address, which is equal only because the embedded struct sits at offset 0 (`Test.go.stg:26-33`). Ballerina has no such address test (`===` is identity), so with Pattern 1 a terminal node's `getParent()` would not be `===` the generated context that holds it, and the tree-shape check every parser test runs would fail; K24's `GetAltNumber` bypass (`trees.go:46-53`) is the same issue. Options: (a) follow Java through a `virt` back-pointer: a public `virt` field (`ParserRuleContext?`) on `BaseParserRuleContext`, and every place above uses `virt` when it is set, else `self`, as K45 does for visitors; how generated contexts set it is decided with Q2; (b) keep Go's `self` and compare by something other than identity in `Test.bal.stg` (a change to the test's logic, and K24 stays unfixed); (c) port Go's `self` now and revisit with Q2. Recommendation: (a). [status: decided 2026-12-02: option (a)]
- **K48** Invoking state of a root context (`parser_rule_context.go:56-60`): Go sets `invokingState` to -1 when `parent` is nil, whatever number is passed; Java's `RuleContext(parent, invokingState)` stores the number as given. Generated code passes `p.GetState()` with a nil parent only for the start rule, when the state is -1 (its initial value, and `ExitRule` restores the root's -1), so the difference is reachable only through direct API use. Options: (a) follow Java (store the number as given), (b) keep Go's test. Recommendation: (a). [status: decided 2026-12-02: follow Java]
- **K49** Adding a nil child (`parser_rule_context.go:120-122, 131-133`): `addTerminalNodeChild` and `AddChild` panic with `Child may not be null`. Java's `addChild(RuleContext)` appends null through `addAnyChild`, and `addChild(TerminalNode)` throws `NullPointerException` from `setParent`. Every caller passes a node it has just created or the current context (`parser.go:447, 484, 526, 551`, and this file's `AddTokenNode`/`AddErrorNode`), so nil never reaches them. Options: (a) follow Java (allow a nil rule child, which needs `Tree?` elements in `children`, an API change), (b) keep Go's panics. Recommendation: (b), and close it as no observable difference, like K37 and K42. [status: closed 2026-12-02: no observable difference; Go's panics kept]
- **K50** Removing the last child of an empty list (`parser_rule_context.go:141-145`): Go's `RemoveLastChild` does nothing when `children` is empty; Java's `removeLastChild()` throws `IndexOutOfBoundsException` (it checks only for null). The one caller, `EnterOuterAlt` (`parser.go:483`), removes the child that `addContextToParseTree` added when the rule was entered, so the list is never empty unless an action turns `BuildParseTrees` on part-way through a rule. Options: (a) follow Java (drop the length test, so `pop()` on an empty array panics), (b) keep Go. Recommendation: (a). [status: decided 2026-12-02: follow Java]

Found while porting `atn_state.go` (file 18), 2026-12-03, verified.

- **K51** Default decision number of a decision state (`atn_state.go:277-288, 346-355, 366-377, 386-397, 420-430, 452-461`): Go's `NewBaseDecisionState` and `NewBlockStartState` set `decision` to -1, but the constructors of the concrete decision states (`BasicBlockStartState`, `PlusLoopbackState`, `PlusBlockStartState`, `StarBlockStartState`, `StarLoopEntryState`, `TokensStartState`) leave it at 0. Java's `DecisionState.decision` starts at -1 for all of them (`DecisionState.java`). The deserializer sets the number of every state listed as a decision (`atn_deserializer.go:307-310`), so the default is seen only for a decision state missing from that list, i.e. a corrupt serialized ATN: Java's `verifyATN` then fails `decision >= 0` (`atn_deserializer.go:529`, `ATNDeserializer.java` `verifyATN`), and Go's passes. No descriptor supplies such an ATN. Options: (a) follow Java (set `decision = -1` in each of those constructors), (b) follow Go. Recommendation: (a). [status: decided 2026-12-03: follow Java]

Found while porting `transition.go` (file 19), 2026-12-03, verified.

- **K52** A nil target (`transition.go:39-53, 137-427`): only `NewBaseTransition` panics on a nil target (`target cannot be nil.`), and no code calls it; every concrete constructor builds its struct literal directly and accepts nil. Java's `Transition(ATNState)` constructor, which every subclass calls, throws `NullPointerException("target cannot be null.")` (`Transition.java`). The deserializer passes `atn.states[trg]` (`atn_deserializer.go` `edgeFactory`), which is nil only for a corrupt serialized ATN, so the difference is reachable only that way or through direct API use. Options: (a) follow Java: each concrete constructor panics on a nil target, with Go's own message from `NewBaseTransition`; (b) follow Go. Recommendation: (a). [status: decided 2026-12-03: follow Java]

Found while porting `atn.go` (file 20), 2026-12-03, verified.

- **K53** Walking up the context in `getExpectedTokens` (`atn.go:169`): Go's `ctx = ctx.GetParent().(RuleContext)` panics when the context has no parent (a type assertion on a nil interface). Java's `ctx = ctx.parent` (`ATN.java` `getExpectedTokens`) sets null and the loop ends. The loop body runs only for a context whose invoking state is `>= 0`; generated code never creates such a context without a parent, so before K48 Go could not reach the panic. Since K48 (a nil-parent context keeps the invoking state it is given), a context built directly with a nil parent and a state `>= 0` reaches it. Options: (a) follow Java (`ctx = <RuleContext?>ctx.getParent()`, ending the loop on nil), (b) follow Go (cast to `RuleContext`, which panics on nil). Recommendation: (a), consistent with K48. [status: decided 2026-12-03: follow Java]

Found while porting `semantic_context.go` (file 21), 2026-12-03, verified. K20 already decides `filterPrecedencePredicates`, the `AND`/`OR` equality and their text (follow Java).

- **K54** Order of the operands of `AND` and `OR` (`semantic_context.go:198-238, 347-388`): the constructors collect operands in a `JStore` and take `operands.Values()`, which iterates a Go map, so Go's order is random. Java collects them in a `HashSet` (`SemanticContext.java` `AND(a, b)`, `OR(a, b)`), whose order follows the operands' hash codes; for `Predicate` and `PrecedencePredicate` operands that order is fixed, but an `OR` inside an `AND` (or the reverse) hashes with `OR.class.hashCode()`, an identity hash, so Java's own order can change from run to run. Ballerina's `JStore.values()` gives insertion order: `a`'s operands, then `b`'s, then the reduced precedence predicate. The order decides which predicate `evaluate` runs first (both are short-circuiting) and the `&&`/`||` text, so it is visible when an AND or OR of two or more predicates with side effects is evaluated. No descriptor does that: none has more than two explicit predicates, and the three that print (`SemPredEvalParser/PredsInGlobalFOLLOW`, `ActionsHidePredsInGlobalFOLLOW`, `DepedentPredsInGlobalFOLLOW`) evaluate one predicate at a time. (Correction after review R-14to21-6: ANDs and ORs of several predicates do occur, from left recursion's precedence predicates (`LeftRecursion/SemPred`, `MultipleActionsPredicatesOptions_1` to `_3`, `Performance/DropLoopEntryBranchInLRRule_*`) and in `SemPredEvalParser/IndependentPredNotPassedOuterCtxToAvoidCastException`, but none prints from them. Insertion order also makes AND/OR equality and hashing order-dependent, which can only reduce deduplication; see D85.) Section 3.5 says to match Java where iteration order reaches the output. Options: (a) keep insertion order (deterministic; a valid Go order; differs from Java's hash order); (b) reproduce Java's `HashSet` order, by emulating `java.util.HashMap`'s bucket layout and resizing over Java's hash codes, which still can't match Java when an operand is an `AND`/`OR`; (c) sort the operands by some fixed key (matches neither). Recommendation: (a), revisiting if a parser test (milestone M2) shows a difference. [status: decided 2026-12-03: option (a), insertion order]

Found by review R-14to21-4 of files 14 to 21, 2026-12-03, verified.

- **K55** Parent of an interpreter context (`parser_rule_context.go:412-421`): Go's `NewBaseInterpreterRuleContext(parent BaseInterpreterRuleContext, ...)` takes the struct by value, so the parent can't be nil and must be an interpreter context; the port takes a non-optional `BaseInterpreterRuleContext`. Java's `InterpreterRuleContext(ParserRuleContext parent, int invokingStateNumber, int ruleIndex)` (`InterpreterRuleContext.java`) takes any context or null, so a root interpreter context can be built. Nothing in Go calls the function (Go has no `ParserInterpreter`), so it is visible only through direct use. Options: (a) follow Java: `ParserRuleContext? parent`; (b) keep Go's parameter type. Recommendation: (a). [status: decided 2026-12-03: follow Java]
- **K56** The "no predicate" context (`semantic_context.go:80`): Go's `SemanticContextNone` is `NewPredicate(-1, -1, false)`, so it is a `Predicate`, equals any other `Predicate(-1, -1, false)`, prints `{-1:-1}?`, hashes as that predicate, and its `evaluate` calls `parser.sempred((), -1, -1)`. Java's `SemanticContext.Empty.Instance` is its own class: `eval` returns false, it equals only itself, it is not a `Predicate`, and its hash and text are `Object`'s. Every runtime caller tests for it by identity before using it (`== SemanticContextNone`: `ATNConfig.String`, the simulators' predicate evaluation), and no predicate in a serialized ATN has rule index -1, so the difference is visible only through direct use. Options: (a) follow Java: a separate `distinct class` for the empty context; (b) keep Go's predicate. Recommendation: (b), and close it as no observable difference, like K37. [status: closed 2026-12-03: no observable difference; Go's predicate kept]
- **K57** Hash seeds of `AND` and `OR` (`semantic_context.go:308-322`): Go seeds the MurmurHash with 37 and 41. Java seeds it with `AND.class.hashCode()` and `OR.class.hashCode()` (`SemanticContext.java`), identity hashes that change between JVM runs, so Java's values can't be reproduced. Hash values don't reach any output. Options: (a) keep Go's fixed seeds; (b) none (Java's seed is not reproducible). Recommendation: (a), and close it as no observable difference. [status: closed 2026-12-03: no observable difference; Go's seeds kept]

Found while porting `prediction_context.go` (file 22), 2026-12-03, all verified. K10 (EMPTY's hash) and K25's `ArrayPredictionContext.String()` item already decide two other differences in the file (follow Java).

- **K58** Merging the empty context in full-context mode (`prediction_context.go:316-355, 90-110, 502-524, 667-678`): Java's `EmptyPredictionContext` extends `SingletonPredictionContext`, so `merge($, x)` of two singletons goes to `mergeSingletons`, where `mergeRoot` (with `rootIsWildcard` false) builds `[x, $]` (parents `[x.parent, null]`); and `merge($, [x,y])` converts `$` to the one-element array `[$]` with a null parent (`new ArrayPredictionContext(SingletonPredictionContext)`), so the merge gives `[x, y, $]`. Go dispatches to `mergeSingletons` only when both have `pcType == PredictionContextSingleton`, which `BasePredictionContextEMPTY` (`pcType` Empty) never has, and `convertToArray` turns `$` into a zero-length array. So in Go full-context merges with `$` drop it: `merge(x, $)` gives `[x]` (the array form of `x`), and `merge($, [x,y])` gives `[x, y]`. Go's `mergeRoot` branches that build `[x, $]` are therefore dead, and would panic if reached, since `NewArrayPredictionContext` calls `Hash()` on the nil parent (Java's `MurmurHash.update(hash, null)` uses 0). `$` in a full-context configuration means that prediction can reach the end of the start rule; the parser simulator's `closure_` follows it at rule stop states (`parser_atn_simulator.go:1020-1022`), and `hasEmptyPath` tests it. Observable difference: full-context (LL) prediction, which every parser test can fall back to after an SLL conflict, can see different reach sets when one configuration has reached the end of the start rule and an equal one hasn't; that can change decisions, ambiguity and context-sensitivity reports near EOF. Tests that may exercise it: `FullContextParsing/*` (15, e.g. `SLLSeesEOFInLLGrammar`, `CtxSensitiveDFA_*`, `AmbigYieldsCtxSensitiveDFA`), and any parser descriptor with an SLL conflict. Options: (a) follow Java: `merge` sends a pair of singleton-or-empty contexts to `mergeSingletons`; `convertToArray` converts `$` as it converts a singleton (`[$]`, nil parent); `NewArrayPredictionContext` hashes a nil parent as 0; `combineCommonParents` leaves nil parents nil (Java's `HashMap` accepts a null key; Go's `JStore` would call `Hash()` on nil); (b) follow Go. Recommendation: (a). [status: decided 2026-12-03: follow Java]
- **K59** Which contexts count as `$` (`prediction_context.go:120-123`, `prediction_context_cache.go:27-29`): Go's `Equals` on the empty context returns true for any context whose `isEmpty()` is true, and for a nil pointer, and `PredictionContextCache.add` returns `BasePredictionContextEMPTY` for any `isEmpty()` context. Java's `EmptyPredictionContext.equals` is `this == o`, and `PredictionContextCache.add` tests `ctx == EmptyPredictionContext.Instance`. The only other contexts with `isEmpty()` true are arrays whose first return state is `$`, i.e. `[$]`, since `$` is always last; under K58 (a) `[$]` exists only inside `merge` as the converted form of `$`, and `mergeArrays` never returns it (two `[$]`s merge to one element, which `SingletonBasePredictionContextCreate` turns back into `$`). A nil argument never reaches `Equals` (`pcSliceEqual` compares return states first, and `$` always goes with a nil parent). So the difference is unreachable through the runtime's callers. Options: (a) follow Java (`Equals` on the empty context is identity only; `add` tests `ctx === BasePredictionContextEMPTY`); (b) keep Go. Recommendation: (a): two one-line changes, and a nil argument gets Java's `false` rather than having to choose between Go's typed-nil `true` and its nil-interface panic. [status: decided 2026-12-03: follow Java]
- **K60** Identity vs equality after a merge or a cache lookup (`prediction_context.go:410-415, 698`): Java's `mergeSingletons` returns `a` only when the merged parent **is** `a.parent` (`==`), and `getCachedContext` rebuilds a context when a cached parent **is not** the original (`!=`). Go uses `Equals` in both places. When the merged or cached parent is equal but not identical, Java returns or builds a new context that equals the one Go returns (same return states, equal parents, same hash), and Java's `mergeSingletons` also records it in the merge cache, which Go doesn't. In Go, `getCachedBasePredictionContext` never rebuilds, since the cache only returns contexts equal to the original. The results are equal by `equals` and `hash`; only object identity and memory sharing differ, and no runtime code tests contexts by identity except `VisitRecord` inside `getCachedBasePredictionContext` itself. Options: (a) follow Java (`===` / `!==`); (b) keep Go. Recommendation: (b), and close it as no observable difference. [status: closed 2026-12-03: no observable difference; Go's Equals kept]

Found while porting `atn_config.go` (file 24), 2026-12-03, both verified. K11 (lexer equality with nil executors) already decides the main difference in the file (follow Java).

- **K61** A lexer configuration compared with a parser configuration (`atn_config.go:304-326`): Java's `LexerATNConfig.equals` returns false when the other is not a `LexerATNConfig`. Go's `LEquals` only checks that the other is an `*ATNConfig`, so a lexer configuration can equal a parser configuration with the same state, alt, contexts and no executor. Lexer and parser configurations never meet in one set or DFA, so the difference is unreachable through the runtime's callers. Options: (a) follow Java: return false when the other's `cType` is not `lexerConfig`; (b) keep Go. Recommendation: (a), a one-line test, consistent with K59. [status: decided 2026-12-03: follow Java]
- **K62** A nil semantic context (`atn_config.go:40-42, 179, 211, 223-225, 295`): Go's `NewATNConfig5` panics on a nil semantic context ("semanticContext cannot be nil"), `String` prints `,<nil>` for one, and `PHash`, `LHash` and `PEquals` would panic calling methods on it. Java's constructors accept null, `toString` skips a null semantic context, `hashCode` uses 0 for it (`MurmurHash.update(hash, null)`), and `equals` throws. Every constructor that the runtime calls gets a non-nil semantic context (`SemanticContextNone`, a copy of another configuration's, or a result of `SemanticContextandContext`, which never returns nil for non-nil input), so the difference is unreachable. Options: (a) follow Java; (b) keep Go. Recommendation: (b), and close it as no observable difference: Go's panic catches a bug earlier than Java's later failure. [status: closed 2026-12-03: no observable difference; Go kept] (Added after the decision, the same case for the prediction context: `LHash` calls `Hash()` on the context without a nil test, where Java hashes null as 0; every lexer configuration has a context, so the port casts and panics as Go does.)

Found while porting `comparators.go` (file 25), 2026-12-03, verified. K27 already decides `ATNConfigComparator.Hash1`'s 64-bit `31*h + x` (Java's 32-bit values, Q8).

- **K63** Nil values in the comparators (`comparators.go:37-46, 98-119`): `ObjEqComparator` calls `Equals` and `Hash` on its argument, so a nil value panics in Go (for `*PredictionContext`, `Equals` on a nil receiver returns true only for another nil), and `ATNAltConfigComparator` calls `Equals`/`Hash` on a configuration's context without a nil test. Java's `ObjectEqualityComparator` treats null as equal only to null and hashes it as 0, and `AltAndContextConfigEqualityComparator.hashCode` hashes a null context as 0 (its `equals` throws, as Go does). No runtime caller passes nil: the collections hold configurations, states, DFA states, semantic contexts and prediction contexts that are never nil, parser configurations always have a context, and the only nil prediction contexts, the `$` parents, are kept out of `combineCommonParents`' store (K58, D95). Options: (a) follow Java (nil tests in `ObjEqComparator` and `ATNAltConfigComparator.Hash1`); (b) keep Go (the port's casts panic on nil). Recommendation: (b), and close it as no observable difference, like K62. [status: closed 2026-12-03: no observable difference; Go kept]

Found while porting `atn_config_set.go` (file 26), 2026-12-03, all verified. K27 already decides `hashCodeConfigs`' 64-bit `31*h + x` (Java's 32-bit values, Q8); Go's 64-bit sum would also overflow and panic in Ballerina.

- **K64** Merging the outer-context depth (`atn_config_set.go:112-117`): Java packs the precedence-filter flag into `reachesIntoOuterContext` as bit `0x40000000` and `add` takes `Math.max` of the raw values (`ATNConfigSet.java:159-164`); Go keeps the flag in its own field and takes the max of the depths. When exactly one of the two configurations has the flag, Java keeps that one's depth, even if the other's is larger; Go keeps the larger depth. The flag is set only together with a depth increment (`ParserATNSimulator.java:1537-1546`, `parser_atn_simulator.go:1140-1148`), so a flagged configuration always has depth 1 or more, and both give a depth above 0 in the same cases. The runtime only tests the depth for `> 0` (`ATNConfigSet.add`, `getAltThatFinishedDecisionEntryRule`); the exact number appears only in `ATNConfig.toString`'s `up=N`, which only debug and trace output prints. Options: (a) follow Java (compare the depths with the flag counted as `0x40000000`, and copy the larger one's depth); (b) keep Go. Recommendation: (b), and close it as no observable difference. [status: closed 2026-12-03: no observable difference; Go kept]
- **K65** Comparing `conflictingAlts` in `Equals` (`atn_config_set.go:200-206`): Java's `equals` compares the two `BitSet` references (`this.conflictingAlts == other.conflictingAlts`, `ATNConfigSet.java`); Go compares their values when both are set. `ParserATNSimulator.computeTargetState` gives every new DFA state with an SLL conflict a freshly computed `conflictingAlts` (`ParserATNSimulator.java`, `parser_atn_simulator.go:379`), so in Java such a state never equals an existing one and `addDFAState` adds it as a new state, while Go reuses the existing state when the configurations and the conflicting alts are equal. The DFA's shape then differs, and 11 descriptors print the parser DFA with `<DumpDFA()>` (`FullContextParsing/AmbigYieldsCtxSensitiveDFA`, `CtxSensitiveDFA_1`, `_2`, `CtxSensitiveDFATwoDiffInput`, `FullContextIF_THEN_ELSEParse_1` to `_6`, `SLLSeesEOFInLLGrammar`). Whether any of them reaches an equal conflict state by two paths is not known; Go passes all 11. Options: (a) follow Java (`===`); (b) keep Go. Recommendation: (a): the expected DFA dumps come from Java. [status: decided 2026-12-03: follow Java]
- **K66** An empty set's `configs` (`atn_config_set.go:25, 207`): Go's `configs` is nil until the first `Add`, and `Equals` requires `b.configs != nil`, so two distinct empty sets are unequal; Java's `configs` is always a list, so they are equal. Empty sets are compared only through DFA states, and the runtime never puts a DFA state with an empty set into a DFA (`ATNSimulatorError` returns before the lookup, and a precedence DFA's empty `s0` isn't stored), so the difference is unreachable. Options: (a) follow Java: `configs` is a non-optional `ATNConfig[]` starting as `[]`, and the `!= nil` term is dropped; (b) keep Go: `ATNConfig[]?`, with a narrowed local copy in every method that reads it (E22). Recommendation: (a), as for `IntervalSet.intervals` (D21). [status: decided 2026-12-03: follow Java]
- **K67** Read-only messages (`atn_config_set.go:83-85, 154-156, 237-239, 251-253`): Go panics with `set is read-only` (`Add`, `OptimizeConfigs`, `Clear`) and `not implemented for read-only sets` (`Contains`); Java throws `IllegalStateException("This set is readonly")` and, from `contains`/`containsFast`, `UnsupportedOperationException("This method is not implemented for readonly sets.")`. No runtime code changes a read-only set or calls `Contains` on one, so no test prints them. Options: (a) follow Java's messages, keeping Go's tests; (b) keep Go's. Recommendation: (a), as for K34. [status: decided 2026-12-03: follow Java]

Found while porting `atn_simulator.go` and `dfa_state.go` (files 27 and 29, ported together because `ATNSimulatorError` is a module variable built with `NewDFAState`), 2026-12-03, all verified.

- **K68** Locking the shared context cache (`atn_simulator.go:21-29`): Go's `getCachedContext` reads and fills `sharedContextCache` with no lock. Java's `getCachedContext` holds `synchronized (sharedContextCache)` around the lookup (`ATNSimulator.java`). Observable only when several parsers or lexers that share one cache run at once; the test driver runs one recognizer on one strand. Options: (a) follow Java: a `lock { }` statement around the call to `getCachedBasePredictionContext` (section 3.6); (b) keep Go. Recommendation: (a): it costs one statement and keeps Java's thread safety. [status: decided 2026-12-03: follow Java]
- **K69** `DFAState.GetAltSet` (`dfa_state.go:93-107`): Go returns every configuration's alt in order, duplicates included (or nil when there are none); Java's `getAltSet` returns a `Set<Integer>` of the distinct alts (or null). Neither runtime calls it, so the difference is reachable only through direct use. Options: (a) follow Java: distinct alts (in an order Java doesn't define); (b) keep Go. Recommendation: (b), and close it as no observable difference. [status: closed 2026-12-03: no observable difference; Go kept]
- **K70** Text of a DFA state with predicates (`dfa_state.go:136-145`): Go prints the predicate list with `fmt.Sprint`, `[(p, 1) (q, 2)]`; Java's `toString` uses `Arrays.toString`, `[(p, 1), (q, 2)]`. `DFAState.toString` appears only in debug and trace output; the DFA dump that tests print goes through `DFASerializer`, which has the same difference (`dfa_serializer.go:97-98`, file 31; DumpDFA output for a parser DFA state with predicates). Options: (a) follow Java (join with `", "` inside brackets); (b) keep Go. Recommendation: (a), the same format `DFASerializer` will need. [status: decided 2026-12-03: follow Java]
- **K71** Default configuration sets (`dfa_state.go:83-86`, `atn_simulator.go:7`): Go's `NewDFAState` replaces nil configs with `NewATNConfigSet(false)`, and `ATNSimulatorError` uses `NewATNConfigSet(false)`; Java's `DFAState()`/`DFAState(int)` and `ATNSimulator.ERROR` use `new ATNConfigSet()`, whose `fullCtx` is true. Every runtime caller of `NewDFAState` passes a set, and nothing adds to, compares or prints the error state's set in a way that shows `fullCtx`, so the difference is unobservable. Options: (a) follow Java (`fullCtx` true); (b) keep Go. Recommendation: (b), and close it as no observable difference. (`dfa.go:40, 103` has the same `false` for a precedence DFA's start state; checked when file 30 is ported.) [status: closed 2026-12-03: no observable difference; Go kept]

Found while porting `ll1_analyzer.go` (file 28), 2026-12-03, verified.

- **K72** Entering a rule during lookahead (`ll1_analyzer.go:182-184, 207-218`): for a rule transition, `look1` builds `newContext := SingletonBasePredictionContextCreate(ctx, followState)` and passes it to `look3`, which pushes the follow state again (`SingletonBasePredictionContextCreate(ctx, t1.followState...)` on the context it was given) before descending. Java's `_LOOK` pushes it once (`LL1Analyzer.java`). In Go, when the called rule ends the analysis returns to the follow state, and when the calling rule then ends it returns to the follow state a second time, with the calling rule and the called rule both off `calledRuleStack`, before going on to the real caller. The second visit repeats work and can follow rule transitions that the first visit skipped because their rule was on the stack. I could not construct a grammar where the resulting set differs (the extra tokens come from rules whose start the analysis had already explored), and Go passes the parser tests that print expected tokens, but I can't rule it out. `Look` is reached through `ATN.NextTokens`, which gives the error strategy's `expecting {...}` sets (`ParserErrors/*` and every test with a syntax error) and its recovery sets. Options: (a) follow Java: `look3` uses the context it is given; (b) keep Go. Recommendation: (a): it is Java's algorithm, and it removes the repeated visits. [status: decided 2026-12-03: follow Java]

Found while porting `dfa.go` (file 30), 2026-12-03, all verified. K71's closure also covers `dfa.go:40, 103`: a precedence DFA's start state is never stored in `states`, compared or printed, so its set's `fullCtx` is unobservable. Go's precedence start state starts with nil `edges` where Java's has an empty array; Go's code treats nil and empty alike (`len`, `append`), so that is not a difference.

- **K73** Changing whether a DFA is a precedence DFA (`dfa.go:96-117`): Go's `setPrecedenceDfa` clears the states, builds a new start state (or sets it to nil) and updates the flag. Java's (deprecated) `setPrecedenceDfa` throws `UnsupportedOperationException("The precedenceDfa field cannot change after a DFA is constructed.")` when the value differs and does nothing otherwise; the flag is fixed by the constructor. Neither runtime calls it, so the difference is reachable only through direct use. Options: (a) follow Java (panic with Java's message when the value differs); (b) keep Go's setter. Recommendation: (b), and close it as no observable difference. [status: closed 2026-12-03: no observable difference; Go kept]
- **K74** Precedence start-state messages (`dfa.go:57-59, 74-76`): Go panics with `only precedence DFAs may contain a precedence start state`; Java throws `IllegalStateException("Only precedence DFAs may contain a precedence start state.")`. The only caller, the parser simulator, tests `getPrecedenceDfa()` first (`parser_atn_simulator.go:126-130, 151-162`), so no test reaches them. Options: (a) follow Java's message; (b) keep Go's. Recommendation: (a), as for K34 and K67. [status: decided 2026-12-03: follow Java]
- **K75** Locking the precedence start state (`dfa.go:82-91`): Java's `setPrecedenceStartState` holds `synchronized (s0)` while it grows and writes `s0.edges`; Go's comment keeps Java's "synchronization on s0 here is ok", but Go takes no lock. Observable only when several parsers share a DFA and run at once. Options: (a) follow Java: a `lock { }` statement around the growth and the write (section 3.6); (b) keep Go. Recommendation: (a), as for K68. [status: decided 2026-12-03: follow Java]

Found while porting `dfa_serializer.go` (file 31), 2026-12-03, both verified. K25 already decides `getEdgeLabel`'s empty literal names (follow Java's `Vocabulary.getDisplayName`).

- **K76** Text of an accepting state with predicates in a DFA dump (`dfa_serializer.go:97-98`): Go prints the list with `fmt.Sprint`, `=>[(p, 1) (q, 2)]`; Java's `getStateString` uses `Arrays.toString`, `=>[(p, 1), (q, 2)]`. This reaches test output through `<DumpDFA()>` (parser) and `showDFA` (lexer) when a DFA state is resolved by predicates; none of the 11 DumpDFA or 6 `showDFA` descriptors' expected outputs has such a state. Options: (a) follow Java, as K70 did for `DFAState.toString`; (b) keep Go. Recommendation: (a). [status: decided 2026-12-03: follow Java]
- **K77** An empty dump (`dfa_serializer.go:38-40, 64-68, 128-130, 153-157`): Go's `String` returns `""` when the DFA has no start state or no edge to print; Java's `toString` returns `null`, and `Parser.dumpDFA` and the Java test driver print it as `null` (`DFA.toString` itself returns `""` for a missing start state, so only "states but no printable edges" gives `null`, e.g. a decision whose only edges lead to the error state). No descriptor's expected output contains `null`, and the other targets' drivers print nothing for an empty dump. Options: (a) follow Java: `toString` returns `string?` with `()` for Java's null, `DFA.toString`/`toLexerString` pass it on, and the parser's `dumpDFA` (file 43) and the test driver print `null` for it; (b) keep Go's `""`. Recommendation: (b), and close it as no observable difference: it would change the API type through three files for a text no test expects. [status: closed 2026-12-03: no observable difference; Go kept]
