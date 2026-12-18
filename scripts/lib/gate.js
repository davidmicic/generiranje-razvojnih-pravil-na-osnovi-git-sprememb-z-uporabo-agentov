const path = require('path');

const ALLOWED_EXTENSIONS = ['.ts', '.tsx', '.js', '.jsx', '.py', '.go', '.rs'];

function countChangedLines(diffContent) {
    let added = 0;
    let removed = 0;

    for (const line of diffContent.split('\n')) {
        if (line.startsWith('+++') || line.startsWith('---')) continue;
        if (line.startsWith('+')) added += 1;
        if (line.startsWith('-')) removed += 1;
    }

    return { added, removed, total: added + removed };
}

function extractChangedExtensions(diffContent) {
    const extensions = new Set();
    const fileLineRegex = /^diff --git a\/(.+?) b\/(.+)$/;

    for (const line of diffContent.split('\n')) {
        const match = line.match(fileLineRegex);
        if (!match) continue;
        const filePath = match[2];
        const ext = path.extname(filePath);
        if (ext) extensions.add(ext);
    }

    return [...extensions];
}

function heuristicGate(diffContent, gateConfig = {}) {
    const minChangedLines = gateConfig.minChangedLines ?? 5;
    const allowedExtensions = gateConfig.allowedExtensions ?? ALLOWED_EXTENSIONS;

    const changes = countChangedLines(diffContent);
    const extensions = extractChangedExtensions(diffContent);

    if (changes.total < minChangedLines) {
        return {
            proceed: false,
            reason: `Only ${changes.total} changed lines (minimum ${minChangedLines}).`,
            changes,
            extensions,
        };
    }

    const hasAllowedExtension =
        extensions.length === 0 ||
        extensions.some((ext) => allowedExtensions.includes(ext));

    if (!hasAllowedExtension) {
        return {
            proceed: false,
            reason: `No allowed source extensions in diff: ${extensions.join(', ') || 'none'}.`,
            changes,
            extensions,
        };
    }

    return {
        proceed: true,
        reason: 'Heuristic gate passed.',
        changes,
        extensions,
    };
}

module.exports = {
    countChangedLines,
    heuristicGate,
};
