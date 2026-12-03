public PredictionContext BasePredictionContextEMPTY = basePredictionContextEMPTYLiteral();

function basePredictionContextEMPTYLiteral() returns PredictionContext {
    PredictionContext p = new;
    p.cachedHash = calculateEmptyHash();
    p.pcType = PredictionContextEmpty;
    p.returnState = BasePredictionContextEmptyReturnState;
    p.id = nextPredictionContextId();
    return p;
}

// PredictionContextCache is Used to cache [PredictionContext] objects. It is used for the shared
// context cash associated with contexts in DFA states. This cache
// can be used for both lexers and parsers.
public class PredictionContextCache {
    JMap cache = new;

    // Add a context to the cache and return it. If the context already exists,
    // return that one instead and do not add a new context to the cache.
    // Protect shared cache from unsafe thread access.
    function add(PredictionContext ctx) returns PredictionContext {
        // K59: Java tests for the EMPTY instance itself; Go tested ctx.isEmpty().
        if ctx === BasePredictionContextEMPTY {
            return BasePredictionContextEMPTY;
        }

        // Put will return the existing entry if it is present (note this is done via Equals, not whether it is
        // the same pointer), otherwise it will add the new entry and return that.
        //
        var [existing, present] = self.cache.get(ctx);
        if present {
            return <PredictionContext>existing;
        }
        _ = self.cache.put(ctx, ctx);
        return ctx;
    }

    public function get(PredictionContext ctx) returns [PredictionContext?, boolean] {
        var [pc, exists] = self.cache.get(ctx);
        return [<PredictionContext?>pc, exists];
    }

    function length() returns int {
        return self.cache.len();
    }
}

public function newPredictionContextCache() returns PredictionContextCache {
    PredictionContextCache p = new;
    p.cache = newJMap(pContextEqInst, PredictionContextCacheCollection, "NewPredictionContextCache()");
    return p;
}
