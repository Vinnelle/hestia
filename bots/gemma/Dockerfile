FROM mirror.vinnel.cloud/library/golang:1.27-alpine@sha256:8a75a689dd0c842764e6df05ff6d8a06fd2c2824f3668352f747bef28e6b39fa AS build
WORKDIR /app

ADD --checksum=sha256:d77240548b1f1505802c80675ae119361a2c5d75100fc0a7dbc2ffddc90f0a98 \
    https://github.com/chat-labs/chat/releases/download/v0.6.1/chat-linux-x86_64 /chat
RUN chmod 0755 /chat

COPY go.mod go.sum ./
RUN go mod download

COPY *.go ./
COPY internal/ ./internal/
RUN CGO_ENABLED=0 go build -trimpath -ldflags=-s -o /gemma .

FROM mirror.vinnel.cloud/library/alpine:3.25@sha256:deacde40308b959536d03736c06b3d40e090189155a25fe244ec5c606cf9dc2e

RUN apk add --no-cache tor curl \
    && adduser -D -u 10001 gemma

COPY --from=build /chat /usr/local/bin/chat
COPY --from=build /gemma /usr/local/bin/gemma

ENV TOR_PATH=/usr/bin/tor CHAT_PATH=/usr/local/bin/chat
USER 10001
ENTRYPOINT ["/usr/local/bin/gemma"]
