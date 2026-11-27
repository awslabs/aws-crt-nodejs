#!/usr/bin/env bash

set -ex

# Use the Node.js version from builder.json.
source ./continuous-delivery/setup-node.sh

# build x64 (assumes we're running on Intel)
npm install --unsafe-perm

# build arm64
# NOTE: This is the only build job that compiles for two different architectures.
# Our release pipeline doesn't currently have an arm64 OSX machine,
# so we use the x64 OSX machine to create both types of binaries.
node ./scripts/build --target-arch arm64
