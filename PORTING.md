# Porting the Go runtime to Ballerina

Rules for mechanically porting the Go runtime to Ballerina, with Java as the semantic source of truth.

Status: draft rules, revised after four external reviews (PORTING_REVIEW.md, PORTING_REVIEW_2.md, PORTING_REVIEW_3.md, PORTING_REVIEW_4.md). Most open questions were decided on 2026-11-30 (section 8). Items still marked **OPEN** need a decision before the code they affect is ported.

Contents:
1. Evidence: Ballerina 2201.14.2 experiments (E1 to E37)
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
- Object-type inclusion `*Parser` in a class makes the compiler check that every method is implemented (E2a's error). **Rule: every class includes the object type(s) of the Go interfaces it implements, but only the most specific ones**, so missing methods are compile errors. Never also include a parent that a child already includes (`*CharStream` and `*IntStream` together is `redeclared symbol`, E23); the class is still a member of the parent type.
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
| Pointer or interface that may be nil | `T?`, tested with `x is ()` / `x !is ()`, which narrows the type **of a local variable only**. A field (`self.x`, `t.source.tokenSource`) is not narrowed (E22): copy it to a local first, `T? x = self.x; if x !is () { ... x ... }`, and write back to the field if the Go code assigns it. There is no `?.` on objects (E5a): write the explicit `if`. `?:` works. |
| nil slice or map that Go tests with `== nil` | `T[]?` / `map<T>?`. Otherwise use a non-optional, initialised `[]` / `{}`. Go's `len(x)` and `range x` accept nil, but Ballerina rejects `.length()` and `foreach` on `T[]?`: narrow a local copy first (E22), e.g. `int n = x is () ? 0 : x.length();`. |
| Struct fields | Every class field gets Go's zero value as its default (`0`, `""`, `false`, `()` for pointers and interfaces, `[]`/`{}` only where the previous row allows), because a field with no default must be set in `init` (E2b). A field holding a struct by value is initialised with that struct's constructor. |
| Struct literal or `new(T)` without a `NewT` function (`TokenSourceCharStreamPair`, `lexer.go:61`) | `T t = new;` followed by one assignment per field named in the literal, in the literal's order. The class `init` stays minimal (section 2). |
| Struct literal with field values as a package-level `var` initializer (`atn_deserialization_options.go:9`, `configuration.go:16`, `jcollect.go:592`, `prediction_context_cache.go:3`) | The module variable is initialized by a call to a module function `<goVarName>Literal()` with the first letter lower-cased (`BasePredictionContextEMPTY` → `basePredictionContextEMPTYLiteral()`), declared right after the variable, whose body applies the previous row and returns the object. A map or slice literal whose elements are struct literals (`jcollect.go:47`) is built whole inside the function the same way (changed 2026-12-01, approved; review R-2to11-9). Statements can't appear at module level, and an anonymous function can't be called inline (E33). Initializing in `init()` instead would change the initialization order (E18). An empty literal `&T{}` is just `new`. Record each one. (Added 2026-12-01.) |
| Value struct with value-receiver methods: `Interval` (`interval_set.go:12-42`) is the only one; `ParseCancellationException` has value receivers but is used through pointers | A class whose instances are **never mutated once stored or shared**, because Go copies the struct on every assignment and Ballerina would share one object. Go mutates an `Interval` field in two places: `interval_set.go:103` writes through the slice (port as `self.intervals[k] = newInterval(v.'start, <old stop>)`, which is the same behaviour), and `interval_set.go:218` writes to a local copy, so in Go the write is lost (part of K19; follow the K19 decision, and never port it as a write to the shared object). |
| Interface | Object type (structural). |
| Type assertion `x.(T)` | `<T>x` (panics on failure, as Go does). |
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

- **Q2 (generated code only) Replacement for embedding.** Pattern 1 is decided for the runtime (below). Still to decide for generated code: (a) delegate the whole Parser surface from each generated parser, or add a `virt` field to `BaseParser` (a deviation) and pass `self.base`; likewise for generated lexers, which embed `*antlr.BaseLexer` (Go.stg:1487) and are needed first (phase 3a in PORT_ORDER.md), although `BaseLexer` already has Go's `Virt`; (b) how generated `<Rule>Context` classes avoid about 30 delegations each. Before deciding, I suggest measuring a T1-style build with a realistic generated parser.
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
