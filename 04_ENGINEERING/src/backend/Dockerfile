FROM golang:alpine AS builder
ENV GOTOOLCHAIN=auto
WORKDIR /app
RUN apk add --no-cache git ca-certificates tzdata
COPY go.mod go.sum ./
RUN go mod download
COPY . .
RUN CGO_ENABLED=0 GOOS=linux GOARCH=amd64 go build -ldflags="-s -w" -o /app/api ./cmd/api

FROM alpine:3.21
WORKDIR /app
RUN apk add --no-cache ca-certificates tzdata postgresql-client curl && \
    curl -fsSL https://gu-st.ru -o /usr/local/share/ca-certificates/russian_trusted_root_ca.crt && \
    curl -fsSL https://gu-st.ru -o /usr/local/share/ca-certificates/russian_trusted_sub_ca.crt && \
    update-ca-certificates
COPY --from=builder /app/api /app/api
COPY --from=builder /app/migrations /app/migrations
EXPOSE 8080
CMD ["/app/api"]
