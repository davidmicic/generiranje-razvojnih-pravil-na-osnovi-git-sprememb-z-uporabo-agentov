#!/usr/bin/env node

const fs = require('fs');
const readline = require('readline');
const path = require('path');

const INCLUDES = [];
const EXCLUDES = [
    'package-lock.json',
    'pnpm-lock.yaml',
    '*.lock',
    '*.png',
    '*.jpg',
];

function globToRegex(glob) {
    const doubleStarPlaceholder = '__DOUBLE_STAR__';
    const escaped = glob.replace(/[.+^${}()|[\]\\]/g, '\\$&');
    const wildcarded = escaped
        .replace(/\x2A\x2A/g, doubleStarPlaceholder)
        .replace(/\x2A/g, '[^/]*')
        .replace(/\x3F/g, '[^/]')
        .replaceAll(doubleStarPlaceholder, '.*');
    return new RegExp(`^${wildcarded}$`);
}

const includeRegexes = INCLUDES.map(globToRegex);
const excludeRegexes = EXCLUDES.map(globToRegex);

function matchesAnyPattern(filePath, regexArray) {
    const fileName = path.posix.basename(filePath);
    return regexArray.some((regex) => regex.test(filePath) || regex.test(fileName));
}

function shouldOutputBlock(filePath) {
    if (!filePath) return true;

    if (includeRegexes.length > 0) {
        return matchesAnyPattern(filePath, includeRegexes);
    }
    if (excludeRegexes.length > 0) {
        return !matchesAnyPattern(filePath, excludeRegexes);
    }
    return true;
}

function extractFilePath(line) {
    const marker = ' b/';
    const bIndex = line.lastIndexOf(marker);
    if (bIndex === -1) return null;

    let targetPath = line.substring(bIndex + marker.length).trim();
    if (targetPath.startsWith('"') && targetPath.endsWith('"')) {
        targetPath = targetPath.slice(1, -1);
    }
    targetPath = targetPath.replace(/\\[0-3][0-7][0-7]/g, '');
    return targetPath;
}

async function main() {
    const args = process.argv.slice(2);
    let inputStream = process.stdin;

    if (args.length > 0) {
        const diffFilePath = path.resolve(args[0]);
        if (!fs.existsSync(diffFilePath)) {
            return;
        }
        inputStream = fs.createReadStream(diffFilePath);
    }

    const rl = readline.createInterface({
        input: inputStream,
        crlfDelay: Infinity,
    });

    let blockBuffer = [];
    let currentFilePath = null;

    function flushBlock() {
        if (blockBuffer.length > 0) {
            if (currentFilePath === null || shouldOutputBlock(currentFilePath)) {
                process.stdout.write(`${blockBuffer.join('\n')}\n`);
            }
        }
        blockBuffer = [];
        currentFilePath = null;
    }

    for await (const line of rl) {
        if (line.startsWith('diff --git')) {
            flushBlock();
            currentFilePath = extractFilePath(line);
        }
        blockBuffer.push(line);
    }

    flushBlock();
}

main().catch((err) => {
    console.error('Fatal processing error:', err);
    process.exit(1);
});
