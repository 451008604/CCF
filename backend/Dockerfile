FROM golang:1.24.13-alpine AS build
WORKDIR /src
COPY go.mod go.sum ./
RUN go mod download
COPY . .
RUN CGO_ENABLED=0 go build -trimpath -o /ccf .

FROM alpine:3.23
RUN apk add --no-cache ca-certificates
WORKDIR /app
COPY --from=build /ccf /app/ccf
COPY res/ /app/res/
USER 65532:65532
ENV HTTP_ADDR=0.0.0.0:3011
EXPOSE 3010 3011
ENTRYPOINT ["/app/ccf"]
CMD ["-full", "-addr", "0.0.0.0:3010"]
