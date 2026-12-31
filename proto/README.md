# Pixeltrace protobuf schema

This directory contains the protobuf definitions of the interfaces used for
communication between major Pixeltrace subsystems.

## Namespaces

Protos are collected by logical scope in the overall architecture. Each
namespace is versioned independently.

### `pixeltrace.coord`: the media coordination layer

The media coordination layer consists of the services responsible for:

- negotiation of media ingestion
- allocating server-side resources necessary to receive media
- routing incoming media to the service that remuxes to persistent storage

### `pixeltrace.data`: the media data layer

### `pixeltrace.mgmt`: the management layer

### `pixeltrace.recording`: the files of a recording

The formats of the files written beside a session's video. Customers decode
these from their own buckets, so this namespace is public: it lives in its own
Buf module under [`public/`](./public/), and must not import any other
namespace here.

### Support / common

These are cross-cutting definitions used from multiple layers.

#### `pixeltrace.types`: common types

#### `pixeltrace.error`: common error types
