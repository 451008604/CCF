# TSRPC Server

## Usage
### Local dev server

Dev server would restart automatically when code changed.

```
npm run dev
```

### Build
```
npm run build
```

### Generate API document

Generate API document in swagger/openapi and markdown format.

```shell
npm run doc
```

### Local room demo

Run `npm run demo` in this directory. The demo accepts local WebSocket connections on port 3010 and uses in-memory rooms. It does not start HTTP, access Redis or notify the external platform. Stop the full server before starting the demo.

### Integration tests

Run `npm test` directly. The suite starts its own WebSocket server on a temporary port and closes it after the tests. See the [project guide](../README.md) for the two-client Godot check.
