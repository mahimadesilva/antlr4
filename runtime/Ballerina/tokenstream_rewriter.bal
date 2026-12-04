// Copyright (c) 2012-2022 The ANTLR Project. All rights reserved.
// Use of this file is governed by the BSD 3-clause license that
// can be found in the LICENSE.txt file in the project root.

//
// Useful for rewriting out a buffered input token stream after doing some
// augmentation or other manipulations on it.

// <p>
// You can insert stuff, replace, and delete chunks. Note that the operations
// are done lazily--only if you convert the buffer to a {@link String} with
// {@link TokenStream#getText()}. This is very efficient because you are not
// moving data around all the time. As the buffer of tokens is converted to
// strings, the {@link #getText()} method(s) scan the input token stream and
// check to see if there is an operation at the current index. If so, the
// operation is done and then normal {@link String} rendering continues on the
// buffer. This is like having multiple Turing machine instruction streams
// (programs) operating on a single input tape. :)</p>
// <p>

// This rewriter makes no modifications to the token stream. It does not ask the
// stream to fill itself up nor does it advance the input cursor. The token
// stream {@link TokenStream#index()} will return the same value before and
// after any {@link #getText()} call.</p>

// <p>
// The rewriter only works on tokens that you have in the buffer and ignores the
// current input cursor. If you are buffering tokens on-demand, calling
// {@link #getText()} halfway through the input will only do rewrites for those
// tokens in the first half of the file.</p>

// <p>
// Since the operations are done lazily at {@link #getText}-time, operations do
// not screw up the token index values. That is, an insert operation at token
// index {@code i} does not change the index values for tokens
// {@code i}+1..n-1.</p>

// <p>
// Because operations never actually alter the buffer, you may always get the
// original token stream back without undoing anything. Since the instructions
// are queued up, you can easily simulate transactions and roll back any changes
// if there is an error just by removing instructions. For example,</p>

// <pre>
// CharStream input = new ANTLRFileStream("input");
// TLexer lex = new TLexer(input);
// CommonTokenStream tokens = new CommonTokenStream(lex);
// T parser = new T(tokens);
// TokenStreamRewriter rewriter = new TokenStreamRewriter(tokens);
// parser.startRule();
// </pre>

// <p>
// Then in the rules, you can execute (assuming rewriter is visible):</p>

// <pre>
// Token t,u;
// ...
// rewriter.insertAfter(t, "text to put after t");}
// rewriter.insertAfter(u, "text after u");}
// System.out.println(rewriter.getText());
// </pre>

// <p>
// You can also have multiple "instruction streams" and get multiple rewrites
// from a single pass over the input. Just name the instruction streams and use
// that name again when printing the buffer. This could be useful for generating
// a C file and also its header file--all from the same buffer:</p>

// <pre>
// rewriter.insertAfter("pass1", t, "text to put after t");}
// rewriter.insertAfter("pass2", u, "text after u");}
// System.out.println(rewriter.getText("pass1"));
// System.out.println(rewriter.getText("pass2"));
// </pre>

// <p>
// If you don't use named rewrite streams, a "default" stream is used as the
// first example shows.</p>

public const string DefaultProgramName = "default";
public const int ProgramInitSize = 100;
public const int MinTokenIndex = 0;

// Define the rewrite operation hierarchy

// K22: an operation's text is nil for Java's null text (a delete); Go used "" for both.
public type RewriteOperation object {

    // Execute the rewrite operation by possibly adding to the buffer.
    // Return the index of the next token to operate on.
    public function execute(string[] buffer) returns int;
    public function toString() returns string;
    public function getInstructionIndex() returns int;
    public function getIndex() returns int;
    public function getText() returns string?;
    public function getOpName() returns string;
    public function getTokens() returns TokenStream?;
    public function setInstructionIndex(int val);
    public function setIndex(int val);
    public function setText(string? val);
    public function setOpName(string val);
    public function setTokens(TokenStream? val);
};

public class BaseRewriteOperation {
    *RewriteOperation;

    //Current index of rewrites list
    int instructionIndex = 0;
    //Token buffer index
    int index = 0;
    //Substitution text
    string? text = ();
    //Actual operation name
    string opName = "";
    //Pointer to token steam
    TokenStream? tokens = ();

    public function getInstructionIndex() returns int {
        return self.instructionIndex;
    }

    public function getIndex() returns int {
        return self.index;
    }

    public function getText() returns string? {
        return self.text;
    }

    public function getOpName() returns string {
        return self.opName;
    }

    public function getTokens() returns TokenStream? {
        return self.tokens;
    }

    public function setInstructionIndex(int val) {
        self.instructionIndex = val;
    }

    public function setIndex(int val) {
        self.index = val;
    }

    public function setText(string? val) {
        self.text = val;
    }

    public function setOpName(string val) {
        self.opName = val;
    }

    public function setTokens(TokenStream? val) {
        self.tokens = val;
    }

    public function execute(string[] _p1) returns int {
        return self.index;
    }

    public function toString() returns string {
        return "<" + self.opName + "@" +
            (<TokenStream>self.tokens).get(self.getIndex()).toString() + ":\"" +
            textOrNull(self.text) + "\">";

    }
}

// textOrNull is Java's string conversion of an operation's text: "null" for a null text (K22).
function textOrNull(string? text) returns string {
    return text is () ? "null" : text;
}

public distinct class InsertBeforeOp {
    *RewriteOperation;

    BaseRewriteOperation base = new;

    public function getInstructionIndex() returns int => self.base.getInstructionIndex();

    public function getIndex() returns int => self.base.getIndex();

    public function getText() returns string? => self.base.getText();

    public function getOpName() returns string => self.base.getOpName();

    public function getTokens() returns TokenStream? => self.base.getTokens();

    public function setInstructionIndex(int val) => self.base.setInstructionIndex(val);

    public function setIndex(int val) => self.base.setIndex(val);

    public function setText(string? val) => self.base.setText(val);

    public function setOpName(string val) => self.base.setOpName(val);

    public function setTokens(TokenStream? val) => self.base.setTokens(val);

    public function execute(string[] buffer) returns int {
        // K22: Java's StringBuilder.append writes "null" for a null text
        buffer.push(textOrNull(self.base.text));
        if (<TokenStream>self.base.tokens).get(self.base.index).getTokenType() != TokenEOF {
            buffer.push((<TokenStream>self.base.tokens).get(self.base.index).getText());
        }
        return self.base.index + 1;
    }

    public function toString() returns string {
        return self.base.toString();
    }
}

public function newInsertBeforeOp(int index, string? text, TokenStream 'stream) returns InsertBeforeOp {
    InsertBeforeOp op = new;
    BaseRewriteOperation base = new;
    base.index = index;
    base.text = text;
    base.opName = "InsertBeforeOp";
    base.tokens = 'stream;
    op.base = base;
    return op;
}

// InsertAfterOp distinguishes between insert after/before to do the "insert after" instructions
// first and then the "insert before" instructions at same index. Implementation
// of "insert after" is "insert before index+1".
public distinct class InsertAfterOp {
    *RewriteOperation;

    BaseRewriteOperation base = new;

    public function getInstructionIndex() returns int => self.base.getInstructionIndex();

    public function getIndex() returns int => self.base.getIndex();

    public function getText() returns string? => self.base.getText();

    public function getOpName() returns string => self.base.getOpName();

    public function getTokens() returns TokenStream? => self.base.getTokens();

    public function setInstructionIndex(int val) => self.base.setInstructionIndex(val);

    public function setIndex(int val) => self.base.setIndex(val);

    public function setText(string? val) => self.base.setText(val);

    public function setOpName(string val) => self.base.setOpName(val);

    public function setTokens(TokenStream? val) => self.base.setTokens(val);

    public function execute(string[] buffer) returns int {
        // K22: Java's StringBuilder.append writes "null" for a null text
        buffer.push(textOrNull(self.base.text));
        if (<TokenStream>self.base.tokens).get(self.base.index).getTokenType() != TokenEOF {
            buffer.push((<TokenStream>self.base.tokens).get(self.base.index).getText());
        }
        return self.base.index + 1;
    }

    public function toString() returns string {
        return self.base.toString();
    }
}

public function newInsertAfterOp(int index, string? text, TokenStream 'stream) returns InsertAfterOp {
    InsertAfterOp op = new;
    BaseRewriteOperation base = new;
    base.index = index + 1;
    base.text = text;
    base.tokens = 'stream;
    op.base = base;
    return op;
}

// ReplaceOp tries to replace range from x..y with (y-x)+1 ReplaceOp
// instructions.
public distinct class ReplaceOp {
    *RewriteOperation;

    BaseRewriteOperation base = new;
    public int lastIndex = 0;

    public function getInstructionIndex() returns int => self.base.getInstructionIndex();

    public function getIndex() returns int => self.base.getIndex();

    public function getText() returns string? => self.base.getText();

    public function getOpName() returns string => self.base.getOpName();

    public function getTokens() returns TokenStream? => self.base.getTokens();

    public function setInstructionIndex(int val) => self.base.setInstructionIndex(val);

    public function setIndex(int val) => self.base.setIndex(val);

    public function setText(string? val) => self.base.setText(val);

    public function setOpName(string val) => self.base.setOpName(val);

    public function setTokens(TokenStream? val) => self.base.setTokens(val);

    public function execute(string[] buffer) returns int {
        // K22: Java tests for a null text; Go tested for "".
        string? text = self.base.text;
        if text !is () {
            buffer.push(text);
        }
        return self.lastIndex + 1;
    }

    public function toString() returns string {
        // K22: Java tests for a null text; Go tested for "". K114: Go's "DeleteOP" is kept.
        if self.base.text is () {
            return "<DeleteOP@" + (<TokenStream>self.base.tokens).get(self.base.index).toString() + ".." +
                (<TokenStream>self.base.tokens).get(self.lastIndex).toString() + ">";
        }
        return "<ReplaceOp@" + (<TokenStream>self.base.tokens).get(self.base.index).toString() + ".." +
            (<TokenStream>self.base.tokens).get(self.lastIndex).toString() + ":\"" + textOrNull(self.base.text) + "\">";
    }
}

public function newReplaceOp(int 'from, int to, string? text, TokenStream 'stream) returns ReplaceOp {
    ReplaceOp op = new;
    BaseRewriteOperation base = new;
    base.index = 'from;
    base.text = text;
    base.opName = "ReplaceOp";
    base.tokens = 'stream;
    op.base = base;
    op.lastIndex = to;
    return op;
}

public class TokenStreamRewriter {
    //Our source stream
    TokenStream? tokens = ();
    // You may have multiple, named streams of rewrite operations.
    //  I'm calling these things "programs."
    //  Maps String (name) &rarr; rewrite (List)
    map<RewriteOperation?[]> programs = {};
    map<int> lastRewriteTokenIndexes = {};

    public function getTokenStream() returns TokenStream {
        return <TokenStream>self.tokens;
    }

    // Rollback the instruction stream for a program so that
    // the indicated instruction (via instructionIndex) is no
    // longer in the stream. UNTESTED!
    public function 'rollback(string programName, int instructionIndex) {
        RewriteOperation?[]? 'is = self.programs[programName];
        if 'is !is () {
            self.programs[programName] = 'is.slice(MinTokenIndex, instructionIndex);
        }
    }

    public function rollbackDefault(int instructionIndex) {
        self.'rollback(DefaultProgramName, instructionIndex);
    }

    // DeleteProgram Reset the program so that no instructions exist
    public function deleteProgram(string programName) {
        self.'rollback(programName, MinTokenIndex); //TODO: double test on that cause lower bound is not included
    }

    public function deleteProgramDefault() {
        self.deleteProgram(DefaultProgramName);
    }

    public function insertAfter(string programName, int index, string? text) {
        // to insert after, just insert before next index (even if past end)
        RewriteOperation op = newInsertAfterOp(index, text, <TokenStream>self.tokens);
        RewriteOperation?[] rewrites = self.getProgram(programName);
        op.setInstructionIndex(rewrites.length());
        self.addToProgram(programName, op);
    }

    public function insertAfterDefault(int index, string? text) {
        self.insertAfter(DefaultProgramName, index, text);
    }

    public function insertAfterToken(string programName, Token token, string? text) {
        self.insertAfter(programName, token.getTokenIndex(), text);
    }

    public function insertBefore(string programName, int index, string? text) {
        RewriteOperation op = newInsertBeforeOp(index, text, <TokenStream>self.tokens);
        RewriteOperation?[] rewrites = self.getProgram(programName);
        op.setInstructionIndex(rewrites.length());
        self.addToProgram(programName, op);
    }

    public function insertBeforeDefault(int index, string? text) {
        self.insertBefore(DefaultProgramName, index, text);
    }

    public function insertBeforeToken(string programName, Token token, string? text) {
        self.insertBefore(programName, token.getTokenIndex(), text);
    }

    public function replace(string programName, int 'from, int to, string? text) {
        if 'from > to || 'from < 0 || to < 0 || to >= (<TokenStream>self.tokens).size() {
            panic error("replace: range invalid: " + 'from.toString() + ".." + to.toString() + "(size=" +
                (<TokenStream>self.tokens).size().toString() + ")");
        }
        RewriteOperation op = newReplaceOp('from, to, text, <TokenStream>self.tokens);
        RewriteOperation?[] rewrites = self.getProgram(programName);
        op.setInstructionIndex(rewrites.length());
        self.addToProgram(programName, op);
    }

    public function replaceDefault(int 'from, int to, string? text) {
        self.replace(DefaultProgramName, 'from, to, text);
    }

    public function replaceDefaultPos(int index, string? text) {
        self.replaceDefault(index, index, text);
    }

    public function replaceToken(string programName, Token 'from, Token to, string? text) {
        self.replace(programName, 'from.getTokenIndex(), to.getTokenIndex(), text);
    }

    public function replaceTokenDefault(Token 'from, Token to, string? text) {
        self.replaceToken(DefaultProgramName, 'from, to, text);
    }

    public function replaceTokenDefaultPos(Token index, string? text) {
        self.replaceTokenDefault(index, index, text);
    }

    // K22: a delete is a replace with Java's null text; Go passed "".
    public function delete(string programName, int 'from, int to) {
        self.replace(programName, 'from, to, ());
    }

    public function deleteDefault(int 'from, int to) {
        self.delete(DefaultProgramName, 'from, to);
    }

    public function deleteDefaultPos(int index) {
        self.deleteDefault(index, index);
    }

    public function deleteToken(string programName, Token 'from, Token to) {
        self.replaceToken(programName, 'from, to, ());
    }

    public function deleteTokenDefault(Token 'from, Token to) {
        self.deleteToken(DefaultProgramName, 'from, to);
    }

    public function getLastRewriteTokenIndex(string programName) returns int {
        int? i = self.lastRewriteTokenIndexes[programName];
        if i is () {
            return -1;
        }
        return i;
    }

    public function getLastRewriteTokenIndexDefault() returns int {
        return self.getLastRewriteTokenIndex(DefaultProgramName);
    }

    public function setLastRewriteTokenIndex(string programName, int i) {
        self.lastRewriteTokenIndexes[programName] = i;
    }

    public function initializeProgram(string name) returns RewriteOperation?[] {
        RewriteOperation?[] 'is = [];
        self.programs[name] = 'is;
        return 'is;
    }

    public function addToProgram(string name, RewriteOperation op) {
        RewriteOperation?[] 'is = self.getProgram(name);
        'is.push(op);
        self.programs[name] = 'is;
    }

    public function getProgram(string name) returns RewriteOperation?[] {
        RewriteOperation?[]? 'is = self.programs[name];
        if 'is is () {
            return self.initializeProgram(name);
        }
        return 'is;
    }

    // GetTextDefault returns the text from the original tokens altered per the
    // instructions given to this rewriter.
    public function getTextDefault() returns string {
        return self.getText(
                DefaultProgramName,
                newInterval(0, (<TokenStream>self.tokens).size() - 1));
    }

    // GetText returns the text from the original tokens altered per the
    // instructions given to this rewriter.
    public function getText(string programName, Interval interval) returns string {
        // Go: rewrites := tsr.programs[programName]; a missing program is a nil slice
        RewriteOperation?[] rewrites = self.programs[programName] ?: [];
        int 'start = interval.'start;
        int stop = interval.stop;
        // ensure start/end are in range
        stop = min(stop, (<TokenStream>self.tokens).size() - 1);
        'start = max('start, 0);
        if rewrites.length() == 0 {
            return (<TokenStream>self.tokens).getTextFromInterval(interval); // no instructions to execute
        }
        string[] buf = [];
        // First, optimize instruction stream
        map<RewriteOperation> indexToOp = reduceToSingleOperationPerIndex(rewrites);
        // Walk buffer, executing instructions and emitting tokens
        int i = 'start;
        while i <= stop && i < (<TokenStream>self.tokens).size() {
            RewriteOperation? op = indexToOp[i.toString()];
            _ = indexToOp.removeIfHasKey(i.toString()); // remove so any left have index size-1
            Token t = (<TokenStream>self.tokens).get(i);
            if op is () {
                // no operation at that index, just dump token
                if t.getTokenType() != TokenEOF {
                    buf.push(t.getText());
                }
                i += 1; // move to next token
            } else {
                i = op.execute(buf); // execute operation and skip
            }
        }
        // include stuff after end if it's last index in buffer
        // So, if they did an insertAfter(lastValidIndex, "foo"), include
        // foo if end==lastValidIndex.
        if stop == (<TokenStream>self.tokens).size() - 1 {
            // Scan any remaining operations after last token
            // should be included (they will be inserts).
            // K117: in the map's insertion order (Go's is random, Java's its HashMap's).
            foreach RewriteOperation op in indexToOp {
                if op.getIndex() >= (<TokenStream>self.tokens).size() - 1 {
                    // K22: Java's StringBuilder.append writes "null" for a null text
                    buf.push(textOrNull(op.getText()));
                }
            }
        }
        return string:'join("", ...buf);
    }
}

public function newTokenStreamRewriter(TokenStream tokens) returns TokenStreamRewriter {
    TokenStreamRewriter t = new;
    t.tokens = tokens;
    t.programs = {
        [DefaultProgramName]: []
    };
    t.lastRewriteTokenIndexes = {};
    return t;
}

// catOpText concatenates two texts with a null text as "" (Java's
// TokenStreamRewriter.catOpText; K22).
function catOpText(string? a, string? b) returns string {
    string x = "";
    string y = "";
    if a !is () {
        x = a;
    }
    if b !is () {
        y = b;
    }
    return x + y;
}

// reduceToSingleOperationPerIndex combines operations and report invalid operations (like
// overlapping replaces that are not completed nested). Inserts to
// same index need to be combined etc...
//
// Here are the cases:
//
//	 I.i.u I.j.v								leave alone, non-overlapping
//	 I.i.u I.i.v								combine: Iivu
//
//	 R.i-j.u R.x-y.v	| i-j in x-y			delete first R
//	 R.i-j.u R.i-j.v							delete first R
//	 R.i-j.u R.x-y.v	| x-y in i-j			ERROR
//	 R.i-j.u R.x-y.v	| boundaries overlap	ERROR
//
//	 Delete special case of replace (text==null):
//	 D.i-j.u D.x-y.v	| boundaries overlap	combine to max(min)..max(right)
//
//	 I.i.u R.x-y.v | i in (x+1)-y			delete I (since insert before
//													we're not deleting i)
//	 I.i.u R.x-y.v | i not in (x+1)-y		leave alone, non-overlapping
//	 R.x-y.v I.i.u | i in x-y				ERROR
//	 R.x-y.v I.x.u 							R.x-y.uv (combine, delete I)
//	 R.x-y.v I.i.u | i not in x-y			leave alone, non-overlapping
//
//	 I.i.u = insert u before op @ index i
//	 R.x-y.u = replace x-y indexed tokens with u
//
// First we need to examine replaces. For any replace op:
//
//  1. wipe out any insertions before op within that range.
//  2. Drop any replace op before that is contained completely within
//     that range.
//  3. Throw exception upon boundary overlap with any previous replace.
//
// Then we can deal with inserts:
//
//  1. for any inserts to same index, combine even if not adjacent.
//  2. for any prior replace with same left boundary, combine this
//     insert with replace and delete this 'replace'.
//  3. throw exception if index in same range as previous replace
//
// Don't actually delete; make op null in list. Easier to walk list.
// Later we can throw as we add to index &rarr; op map.
//
// Note that I.2 R.2-2 will wipe out I.2 even though, technically, the
// inserted stuff would be before the 'replace' range. But, if you
// add tokens in front of a method body '{' and then delete the method
// body, I think the stuff before the '{' you added should disappear too.
//
// The func returns a map from token index to operation.
function reduceToSingleOperationPerIndex(RewriteOperation?[] rewrites) returns map<RewriteOperation> {
    // WALK REPLACES
    foreach int i in 0 ..< rewrites.length() {
        RewriteOperation? op = rewrites[i];
        if op is () {
            continue;
        }
        if op !is ReplaceOp {
            continue;
        }
        ReplaceOp rop = op;
        // Wipe prior inserts within range
        int j = 0;
        while j < i && j < rewrites.length() {
            // K22: Java's getKindOfOps(rewrites, InsertBeforeOp.class, i) also returns the
            // InsertAfterOps, a subclass of InsertBeforeOp; Go tested only *InsertBeforeOp.
            RewriteOperation? iop0 = rewrites[j];
            if iop0 is InsertBeforeOp || iop0 is InsertAfterOp {
                RewriteOperation iop = iop0;
                if iop.getIndex() == rop.base.index {
                    // E.g., insert before 2, delete 2..2; update replace
                    // text to include insert before, kill insert
                    rewrites[iop.getInstructionIndex()] = ();
                    // K22: Java tests the replace's text for null, and its iop.text.toString()
                    // fails on a null insert text, as the casts do.
                    string? ropText = rop.base.text;
                    if ropText !is () {
                        rop.base.text = <string>iop.getText() + ropText;
                    } else {
                        rop.base.text = <string>iop.getText();
                    }
                } else if iop.getIndex() > rop.base.index && iop.getIndex() <= rop.lastIndex {
                    // delete insert as it's a no-op.
                    rewrites[iop.getInstructionIndex()] = ();
                }
            }
            j += 1;
        }
        // Drop any prior replaces contained within
        j = 0;
        while j < i && j < rewrites.length() {
            RewriteOperation? prevop0 = rewrites[j];
            if prevop0 is ReplaceOp {
                ReplaceOp prevop = prevop0;
                if prevop.base.index >= rop.base.index && prevop.lastIndex <= rop.lastIndex {
                    // delete replace as it's a no-op.
                    rewrites[prevop.base.instructionIndex] = ();
                    j += 1;
                    continue;
                }
                // throw exception unless disjoint or identical
                boolean disjoint = prevop.lastIndex < rop.base.index || prevop.base.index > rop.lastIndex;
                // Delete special case of replace (text==null):
                // D.i-j.u D.x-y.v	| boundaries overlap	combine to max(min)..max(right)
                // K22: Java tests for null texts (deletes); Go tested for "". K115: Java also
                // prints "new rop ..." here; Go doesn't.
                if prevop.base.text is () && rop.base.text is () && !disjoint {
                    rewrites[prevop.base.instructionIndex] = ();
                    rop.base.index = min(prevop.base.index, rop.base.index);
                    rop.lastIndex = max(prevop.lastIndex, rop.lastIndex);
                } else if !disjoint {
                    panic error("replace op boundaries of " + rop.toString() + " overlap with previous " + prevop.toString());
                }
            }
            j += 1;
        }
    }
    // WALK INSERTS
    foreach int i in 0 ..< rewrites.length() {
        RewriteOperation? op = rewrites[i];
        if op is () {
            continue;
        }
        //hack to replicate inheritance in composition
        boolean iok = rewrites[i] is InsertBeforeOp;
        boolean aok = rewrites[i] is InsertAfterOp;
        if !iok && !aok {
            continue;
        }
        RewriteOperation iop = op;
        // combine current insert with prior if any at same index
        // deviating a bit from TokenStreamRewriter.java - hard to incorporate inheritance logic
        int j = 0;
        while j < i && j < rewrites.length() {
            RewriteOperation? nextIop = rewrites[j];
            if nextIop is InsertAfterOp {
                if nextIop.base.index == iop.getIndex() {
                    // K22: Java's catOpText reads a null text as ""
                    iop.setText(catOpText(nextIop.base.text, iop.getText()));
                    rewrites[j] = ();
                }
            }
            RewriteOperation? prevIop = rewrites[j];
            if prevIop is InsertBeforeOp {
                if prevIop.base.index == iop.getIndex() {
                    iop.setText(catOpText(iop.getText(), prevIop.base.text));
                    rewrites[prevIop.base.instructionIndex] = ();
                }
            }
            j += 1;
        }
        // look for replaces where iop.index is in range; error
        j = 0;
        while j < i && j < rewrites.length() {
            RewriteOperation? rop0 = rewrites[j];
            if rop0 is ReplaceOp {
                ReplaceOp rop = rop0;
                if iop.getIndex() == rop.base.index {
                    rop.base.text = catOpText(iop.getText(), rop.base.text);
                    rewrites[i] = ();
                    j += 1;
                    continue;
                }
                if iop.getIndex() >= rop.base.index && iop.getIndex() <= rop.lastIndex {
                    panic error("insert op " + iop.toString() + " within boundaries of previous " + rop.toString());
                }
            }
            j += 1;
        }
    }
    map<RewriteOperation> m = {};
    foreach int i in 0 ..< rewrites.length() {
        RewriteOperation? op = rewrites[i];
        if op is () {
            continue;
        }
        if m.hasKey(op.getIndex().toString()) {
            panic error("should only be one op per index");
        }
        m[op.getIndex().toString()] = op;
    }
    return m;
}

//
//	Quick fixing Go lack of overloads
//

function max(int a, int b) returns int {
    if a > b {
        return a;
    } else {
        return b;
    }
}

function min(int a, int b) returns int {
    if a < b {
        return a;
    } else {
        return b;
    }
}
