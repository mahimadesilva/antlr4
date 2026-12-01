// Copyright (c) 2012-2022 The ANTLR Project. All rights reserved.
// Use of this file is governed by the BSD 3-clause license that
// can be found in the LICENSE.txt file in the project root.

ATNDeserializationOptions defaultATNDeserializationOptions_ = defaultATNDeserializationOptionsLiteral();

function defaultATNDeserializationOptionsLiteral() returns ATNDeserializationOptions {
    ATNDeserializationOptions o = new;
    o.readOnly_ = true;
    o.verifyATN_ = true;
    o.generateRuleBypassTransitions_ = false;
    return o;
}

public class ATNDeserializationOptions {
    boolean readOnly_ = false;
    boolean verifyATN_ = false;
    boolean generateRuleBypassTransitions_ = false;

    public function readOnly() returns boolean {
        return self.readOnly_;
    }

    public function setReadOnly(boolean readOnly) {
        // K33: follows Java's makeReadOnly(), which never throws and can't be undone.
        if self.readOnly_ && !readOnly {
            panic error("The object is read only.");
        }
        self.readOnly_ = readOnly;
    }

    public function verifyATN() returns boolean {
        return self.verifyATN_;
    }

    public function setVerifyATN(boolean verifyATN) {
        if self.readOnly_ {
            panic error("The object is read only.");
        }
        self.verifyATN_ = verifyATN;
    }

    public function generateRuleBypassTransitions() returns boolean {
        return self.generateRuleBypassTransitions_;
    }

    public function setGenerateRuleBypassTransitions(boolean generateRuleBypassTransitions) {
        if self.readOnly_ {
            panic error("The object is read only.");
        }
        self.generateRuleBypassTransitions_ = generateRuleBypassTransitions;
    }
}

//goland:noinspection GoUnusedExportedFunction
public function defaultATNDeserializationOptions() returns ATNDeserializationOptions {
    // K32: follows Java's getDefaultOptions(), which returns the shared read-only instance.
    return defaultATNDeserializationOptions_;
}

public function newATNDeserializationOptions(ATNDeserializationOptions? other) returns ATNDeserializationOptions {
    ATNDeserializationOptions o = new;
    if other !is () {
        o.readOnly_ = other.readOnly_;
        o.verifyATN_ = other.verifyATN_;
        o.generateRuleBypassTransitions_ = other.generateRuleBypassTransitions_;
        o.readOnly_ = false;
    } else {
        // K31: follows Java's no-argument constructor, which sets verifyATN.
        o.verifyATN_ = true;
    }
    return o;
}
