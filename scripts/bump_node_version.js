/**
 * Copyright Amazon.com, Inc. or its affiliates. All Rights Reserved.
 * SPDX-License-Identifier: Apache-2.0.
 */

/**
 * Sets the Node.js major version everywhere it is used, with builder.json variables.node_version as the source.
 *
 * Usage:
 *   node scripts/bump_node_version.js <major> [--dry-run]   Set node_version and copy it to every file below.
 *   node scripts/bump_node_version.js --check               Fail if any file below disagrees with builder.json.
 *
 * Files kept in sync with builder.json:
 *   - lib/native/crt.ts                 MINIMUM_SUPPORTED_NODE_MAJOR_VERSION
 *   - continuous-delivery/*.yml         NODE_VERSION in pack, publish, test-version-exists, test-deploy-source
 *   - package.json files                devDependencies @types/node (root, elasticurl sample, mqtt5 canary)
 *   - README.md                         "* Node <major>+" build prerequisite
 */
const fs = require('fs');
const path = require('path');
const https = require('https');

const repoRoot = path.resolve(__dirname, '..');

const BUILDER_JSON = 'builder.json';
const CRT_TS = 'lib/native/crt.ts';
const README = 'README.md';
const BUILDSPECS = [
    'continuous-delivery/pack.yml',
    'continuous-delivery/publish.yml',
    'continuous-delivery/test-version-exists.yml',
    'continuous-delivery/test-deploy-source.yml',
];
const PACKAGE_FILES = [
    'package.json',
    'samples/node/elasticurl/package.json',
    'canary/mqtt5/package.json',
];

const BUILDER_VERSION_RE = /("node_version":\s*")[^"]*(")/;
const CRT_TS_RE = /(const MINIMUM_SUPPORTED_NODE_MAJOR_VERSION = )\d+(;)/;
const BUILDSPEC_RE = /(^\s*NODE_VERSION:\s*")[^"]*(")/m;
const TYPES_NODE_RE = /("@types\/node":\s*")[^"]*(")/;
const README_RE = /(^\* Node )\d+(\+)/m;

function read(relPath) {
    return fs.readFileSync(path.join(repoRoot, relPath), 'utf8');
}

/** Returns the major version that a file currently holds, or null when the pattern is missing. */
function currentMajor(relPath, re) {
    const match = read(relPath).match(re);
    if (!match) {
        return null;
    }
    const value = match[0].slice(match[1].length, match[0].length - match[2].length);
    return value.replace(/^[^\d]*/, '').split('.')[0];
}

/** Fetches the highest @types/node release for the given major from the npm registry, or null on failure. */
function fetchLatestTypesNode(major) {
    return new Promise((resolve) => {
        const req = https.get('https://registry.npmjs.org/@types/node', { timeout: 10000 }, (res) => {
            if (res.statusCode !== 200) {
                res.resume();
                return resolve(null);
            }
            let body = '';
            res.on('data', (chunk) => (body += chunk));
            res.on('end', () => {
                try {
                    const best = Object.keys(JSON.parse(body).versions || {})
                        .filter((v) => v.split('.')[0] === major && !v.includes('-'))
                        .sort((a, b) => {
                            const pa = a.split('.').map(Number);
                            const pb = b.split('.').map(Number);
                            return pa[1] - pb[1] || pa[2] - pb[2];
                        })
                        .pop();
                    resolve(best || null);
                } catch {
                    resolve(null);
                }
            });
        });
        req.on('error', () => resolve(null));
        req.on('timeout', () => {
            req.destroy();
            resolve(null);
        });
    });
}

/** Rewrites the value captured by re in relPath, printing the change. */
function edit(relPath, re, value, dryRun) {
    const before = read(relPath);
    if (!re.test(before)) {
        console.error(`error: pattern not found in ${relPath}`);
        process.exitCode = 1;
        return;
    }
    const after = before.replace(re, `$1${value}$2`);
    if (before === after) {
        console.log(`no change:    ${relPath}`);
        return;
    }
    if (!dryRun) {
        fs.writeFileSync(path.join(repoRoot, relPath), after);
    }
    console.log(`${dryRun ? 'would update' : 'updated     '}: ${relPath} -> ${value}`);
}

function check() {
    const want = currentMajor(BUILDER_JSON, BUILDER_VERSION_RE);
    if (!want) {
        console.error(`error: variables.node_version not found in ${BUILDER_JSON}`);
        process.exit(1);
    }

    const targets = [
        [CRT_TS, CRT_TS_RE],
        [README, README_RE],
        ...BUILDSPECS.map((f) => [f, BUILDSPEC_RE]),
        ...PACKAGE_FILES.map((f) => [f, TYPES_NODE_RE]),
    ];

    let mismatched = false;
    for (const [relPath, re] of targets) {
        const found = currentMajor(relPath, re);
        if (found !== want) {
            console.error(`mismatch: ${relPath} has ${found === null ? 'no version' : found}, builder.json node_version is ${want}`);
            mismatched = true;
        }
    }

    if (mismatched) {
        console.error(`\nRun: node scripts/bump_node_version.js ${want}`);
        process.exit(1);
    }
    console.log(`All files match builder.json node_version ${want}.`);
}

async function bump(major, dryRun) {
    const resolved = await fetchLatestTypesNode(major);
    const typesSpec = resolved ? `^${resolved}` : `^${major}`;
    if (!resolved) {
        console.warn(`warn: could not look up @types/node@${major}.x on npm, using "${typesSpec}"`);
    }

    edit(BUILDER_JSON, BUILDER_VERSION_RE, major, dryRun);
    edit(CRT_TS, CRT_TS_RE, major, dryRun);
    edit(README, README_RE, major, dryRun);
    for (const relPath of BUILDSPECS) {
        edit(relPath, BUILDSPEC_RE, major, dryRun);
    }
    for (const relPath of PACKAGE_FILES) {
        edit(relPath, TYPES_NODE_RE, typesSpec, dryRun);
    }

    if (!dryRun) {
        console.log('\nNext: run npm install to refresh package-lock.json, then review with git diff.');
    }
}

const args = process.argv.slice(2);
if (args.includes('--check')) {
    check();
} else {
    const major = args.find((a) => !a.startsWith('--'));
    if (!major || !/^\d+$/.test(major)) {
        console.error('Usage: node scripts/bump_node_version.js <major> [--dry-run]');
        console.error('       node scripts/bump_node_version.js --check');
        process.exit(1);
    }
    bump(major, args.includes('--dry-run'));
}
