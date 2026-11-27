#!/bin/bash
#run build script in manylinux_2_28 docker image
set -ex

DOCKER_IMAGE=123124136734.dkr.ecr.us-east-1.amazonaws.com/aws-crt-manylinux_2_28-aarch64:latest

$(aws --region us-east-1 ecr get-login --no-include-email)

docker pull $DOCKER_IMAGE

docker run --rm \
    --mount type=bind,source=`pwd`,target=/aws-crt-nodejs \
    --workdir /aws-crt-nodejs \
    --entrypoint /bin/bash \
    $DOCKER_IMAGE \
    continuous-delivery/build-manylinux-aarch64.sh
