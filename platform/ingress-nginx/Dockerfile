FROM mirror.vinnel.cloud/library/golang:1.27-alpine@sha256:8a75a689dd0c842764e6df05ff6d8a06fd2c2824f3668352f747bef28e6b39fa AS build
RUN apk add --no-cache bash
WORKDIR /src
COPY . .
ARG TAG
ARG COMMIT_SHA
ENV GOFLAGS=-buildvcs=false GOTOOLCHAIN=local
RUN PKG=k8s.io/ingress-nginx ARCH=amd64 REPO_INFO=https://github.com/chainguard-forks/ingress-nginx TAG="$TAG" COMMIT_SHA="$COMMIT_SHA" build/build.sh

FROM scratch
COPY --from=build /src/rootfs/bin/amd64/ /
