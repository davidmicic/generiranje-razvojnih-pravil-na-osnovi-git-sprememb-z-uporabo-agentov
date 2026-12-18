const fs = require('fs');
const path = require('path');

function listRuleFiles(rulesDir) {
    if (!fs.existsSync(rulesDir)) {
        return [];
    }

    return fs
        .readdirSync(rulesDir, { withFileTypes: true })
        .filter((entry) => entry.isFile() && /\.(md|mdc)$/i.test(entry.name))
        .map((entry) => path.join(rulesDir, entry.name));
}

function extractTitle(content) {
    const match = content.match(/^#\s+(.+)$/m);
    return match ? match[1].trim() : path.basename(content);
}

function summarizeRule(filePath) {
    const content = fs.readFileSync(filePath, 'utf8');
    // Skip provenance comments so the preview shows the rule itself.
    const lines = content.split('\n').filter((line) => !/^<!--.*-->$/.test(line.trim()));
    const title = extractTitle(content);
    const purposeLine = lines.find((line) => /^\*\*Purpose\*\*/i.test(line.trim()));
    const preview = lines.slice(0, 12).join('\n');

    return {
        file: filePath,
        fileName: path.basename(filePath),
        title,
        purpose: purposeLine || '',
        preview,
    };
}

function loadRulesSummary(rulesDir) {
    return listRuleFiles(rulesDir).map(summarizeRule);
}

function formatRulesSummaryForPrompt(summaries) {
    if (summaries.length === 0) {
        return 'No existing rules found.';
    }

    return summaries
        .map(
            (rule, index) =>
                `${index + 1}. ${rule.fileName}\n   Title: ${rule.title}\n   ${rule.purpose}\n   Preview:\n${rule.preview}`
        )
        .join('\n\n');
}

function readRuleContent(filePath) {
    if (!filePath || !fs.existsSync(filePath)) {
        return null;
    }
    return fs.readFileSync(filePath, 'utf8');
}

function grepRules(summaries, query) {
    const normalized = query.toLowerCase();
    return summaries.filter((rule) => {
        const haystack = `${rule.title} ${rule.preview}`.toLowerCase();
        return haystack.includes(normalized);
    });
}

module.exports = {
    listRuleFiles,
    loadRulesSummary,
    formatRulesSummaryForPrompt,
    readRuleContent,
    grepRules,
};
