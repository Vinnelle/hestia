FROM mirror.vinnel.cloud/library/golang:1.27-alpine@sha256:8a75a689dd0c842764e6df05ff6d8a06fd2c2824f3668352f747bef28e6b39fa AS gosu
RUN apk add --no-cache git
RUN git clone --quiet --depth 1 --branch 1.20 https://github.com/tianon/gosu /src
WORKDIR /src
RUN CGO_ENABLED=0 GOTOOLCHAIN=local go build -trimpath -ldflags='-s -w' -o /gosu .

FROM mirror.vinnel.cloud/library/postgres:19-alpine@sha256:6b82e2d3451fb17269ec8993e3aaad8e02f8d729c8c207a0a3cb83a3e938b6b8
RUN apk upgrade --no-cache
COPY --from=gosu /gosu /usr/local/bin/gosu
