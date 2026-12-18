const fs = require('fs');
const path = require('path');

class RunLogger {
    constructor(runId) {
        this.runId = runId;
        this.startedAt = new Date().toISOString();
        this.steps = [];
        this.llmCalls = 0;
        this.tokensIn = 0;
        this.tokensOut = 0;
    }

    logStep(name, data = {}) {
        this.steps.push({
            name,
            at: new Date().toISOString(),
            ...data,
        });
    }

    logLlmCall(step, usage = {}) {
        this.llmCalls += 1;
        if (usage.promptTokens) this.tokensIn += usage.promptTokens;
        if (usage.responseTokens) this.tokensOut += usage.responseTokens;
        this.logStep(`llm:${step}`, usage);
    }

    finish(result) {
        return {
            runId: this.runId,
            startedAt: this.startedAt,
            finishedAt: new Date().toISOString(),
            llmCalls: this.llmCalls,
            tokensIn: this.tokensIn,
            tokensOut: this.tokensOut,
            steps: this.steps,
            result,
        };
    }

    writeMetrics(outputPath, result) {
        if (!outputPath) return;
        fs.mkdirSync(path.dirname(outputPath), { recursive: true });
        fs.writeFileSync(outputPath, JSON.stringify(this.finish(result), null, 2));
    }
}

module.exports = { RunLogger };
