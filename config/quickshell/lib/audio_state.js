function emptyState() {
    return {
        version: 1,
        sinks: {},
        sources: {}
    };
}

function clampVolume(value) {
    const num = Number(value);
    if (!isFinite(num))
        return 0;
    return Math.round(Math.max(0, Math.min(1, num)) * 1000) / 1000;
}

function isPersistableNode(name) {
    return typeof name === "string" && name.length > 0 && name !== "auto_null";
}

function parseState(text) {
    const fallback = emptyState();
    if (!text || typeof text !== "string")
        return fallback;
    try {
        const parsed = JSON.parse(text);
        if (!parsed || typeof parsed !== "object")
            return fallback;
        const result = emptyState();
        for (const kind of ["sinks", "sources"]) {
            const bucket = parsed[kind];
            if (bucket && typeof bucket === "object" && !Array.isArray(bucket)) {
                for (const name of Object.keys(bucket)) {
                    const entry = bucket[name];
                    if (isPersistableNode(name) && entry && typeof entry === "object" && isFinite(Number(entry.volume))) {
                        result[kind][name] = {
                            volume: clampVolume(entry.volume),
                            muted: !!entry.muted
                        };
                    }
                }
            }
        }
        return result;
    } catch (_) {
        return fallback;
    }
}

function serializeState(state) {
    const safe = (state && typeof state === "object") ? state : emptyState();
    return JSON.stringify({
        version: 1,
        sinks: safe.sinks || {},
        sources: safe.sources || {}
    }, null, 2) + "\n";
}

function recordNodeState(state, kind, name, volume, muted) {
    const base = (state && typeof state === "object") ? state : emptyState();
    const next = {
        version: 1,
        sinks: Object.assign({}, base.sinks || {}),
        sources: Object.assign({}, base.sources || {})
    };
    if ((kind !== "sinks" && kind !== "sources") || !isPersistableNode(name))
        return next;
    const num = Number(volume);
    if (!isFinite(num))
        return next;
    next[kind][name] = {
        volume: clampVolume(num),
        muted: !!muted
    };
    return next;
}

function resolveRestoreTarget(state, restoredMap, kind, name) {
    if (!state || !restoredMap || (kind !== "sinks" && kind !== "sources") || !isPersistableNode(name))
        return null;
    if (restoredMap[name])
        return null;
    restoredMap[name] = true;
    const bucket = state[kind];
    if (!bucket || !bucket[name])
        return null;
    return {
        volume: clampVolume(bucket[name].volume),
        muted: !!bucket[name].muted
    };
}

if (typeof module !== "undefined" && module.exports) {
    module.exports = {
        emptyState,
        clampVolume,
        isPersistableNode,
        parseState,
        serializeState,
        recordNodeState,
        resolveRestoreTarget
    };
}
