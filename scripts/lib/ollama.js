const fs = require('fs');
const path = require('path');

function estimateTokens(text) {
    return Math.ceil(text.length / 4);
}

async function callOllama({ url, model, prompt, temperature = 0, seed = 42 }) {
    const body = {
        model,
        prompt,
        stream: false,
        options: {
            temperature,
            seed,
        },
    };

    const response = await fetch(url, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(body),
    });

    if (!response.ok) {
        const errorText = await response.text();
        throw new Error(`Ollama request failed (${response.status}): ${errorText}`);
    }

    const data = await response.json();
    const text = data.response || '';

    return {
        text,
        usage: {
            promptTokens: data.prompt_eval_count ?? estimateTokens(prompt),
            responseTokens: data.eval_count ?? estimateTokens(text),
        },
    };
}

function extractJson(text) {
    const fenced = text.match(/```(?:json)?\s*([\s\S]*?)```/i);
    const candidate = fenced ? fenced[1].trim() : text.trim();

    try {
        return JSON.parse(candidate);
    } catch (_) {
        const start = candidate.indexOf('{');
        const end = candidate.lastIndexOf('}');
        if (start === -1 || end === -1) {
            throw new Error('Could not parse JSON from model response.');
        }
        return JSON.parse(candidate.slice(start, end + 1));
    }
}

function loadPrompt(promptsDir, fileName) {
    const promptPath = path.join(promptsDir, fileName);
    return fs.readFileSync(promptPath, 'utf8');
}

module.exports = {
    callOllama,
    extractJson,
    loadPrompt,
    estimateTokens,
};
