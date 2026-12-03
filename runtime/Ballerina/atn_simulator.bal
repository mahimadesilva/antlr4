// Copyright (c) 2012-2022 The ANTLR Project. All rights reserved.
// Use of this file is governed by the BSD 3-clause license that
// can be found in the LICENSE.txt file in the project root.

public DFAState ATNSimulatorError = newDFAState(0x7FFFFFFF, newATNConfigSet(false));

public type IATNSimulator object {
    public function sharedContextCache() returns PredictionContextCache?;
    public function ATN() returns ATN?;
    public function decisionToDFA() returns DFA[];
};

public class BaseATNSimulator {
    *IATNSimulator;

    ATN? atn = ();
    PredictionContextCache? sharedContextCache_ = ();
    DFA[] decisionToDFA_ = [];

    function getCachedContext(PredictionContext? context) returns PredictionContext? {
        PredictionContextCache? sharedContextCache = self.sharedContextCache_;
        if sharedContextCache is () {
            return context;
        }

        // K68: Java holds synchronized (sharedContextCache) here; Go takes no lock.
        lock {
            //visited := NewJMap[*PredictionContext, *PredictionContext, Comparator[*PredictionContext]](pContextEqInst, PredictionVisitedCollection, "Visit map in getCachedContext()")
            VisitRecord visited = newVisitRecord();
            return getCachedBasePredictionContext(<PredictionContext>context, sharedContextCache, visited);
        }
    }

    public function sharedContextCache() returns PredictionContextCache? {
        return self.sharedContextCache_;
    }

    public function ATN() returns ATN? {
        return self.atn;
    }

    public function decisionToDFA() returns DFA[] {
        return self.decisionToDFA_;
    }
}
