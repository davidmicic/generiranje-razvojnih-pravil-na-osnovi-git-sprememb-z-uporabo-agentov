const fs = require('fs');
const path = require('path');

function loadConfig(configPath) {
    const resolved = path.resolve(configPath);
    return JSON.parse(fs.readFileSync(resolved, 'utf8'));
}

function getProjectRoot() {
    return path.resolve(__dirname, '..', '..');
}

function resolveFromRoot(relativePath) {
    return path.resolve(getProjectRoot(), relativePath);
}

module.exports = {
    loadConfig,
    getProjectRoot,
    resolveFromRoot,
};
