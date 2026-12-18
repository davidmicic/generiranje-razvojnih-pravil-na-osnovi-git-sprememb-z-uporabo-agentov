function validateSkillMarkdown(content) {
    const errors = [];

    if (!content || !content.trim()) {
        errors.push('Output is empty.');
        return { valid: false, errors };
    }

    if (!/^#\s+.+/m.test(content)) {
        errors.push('Missing markdown title (# Title).');
    }

    if (!/\*\*Purpose\*\*/i.test(content) && !/^##?\s+Purpose/m.test(content)) {
        errors.push('Missing Purpose section.');
    }

    if (!/\*\*Rules\*\*/i.test(content) && !/^##?\s+Rules/m.test(content)) {
        errors.push('Missing Rules section.');
    }

    if (content.length < 120) {
        errors.push('Output is too short to be a useful skill.');
    }

    return {
        valid: errors.length === 0,
        errors,
    };
}

function validateJsonSchema(payload, requiredFields) {
    const errors = [];

    if (!payload || typeof payload !== 'object') {
        return { valid: false, errors: ['Response is not a JSON object.'] };
    }

    for (const field of requiredFields) {
        if (!(field in payload)) {
            errors.push(`Missing required field: ${field}`);
        }
    }

    return { valid: errors.length === 0, errors };
}

module.exports = {
    validateSkillMarkdown,
    validateJsonSchema,
};
