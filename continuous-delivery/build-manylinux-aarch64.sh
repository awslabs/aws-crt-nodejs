#!/usr/bin/env bash
set -ex

# Use the Node.js version from builder.json.
source ./continuous-delivery/setup-node.sh

npm install --unsafe-perm
