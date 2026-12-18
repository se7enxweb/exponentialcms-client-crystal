# Changelog

## 0.0.2

- Updated: The client is generated from the kernel's core contract `share/api/exponential-core.openapi.json`
  (schema `32822b8b68a6`, published by se7enxweb/exponential since `d867300022`, before `da5fb4df49c5`), the read API with the editorial, media and access feature sets. The scripts take
  `CONTRACT=core|extended` (default core).
- Added: The operations of the editorial, media and access feature sets: drafts, versions, diff, locks, locations,
  translations, approval, scheduling, preview tokens, uploads, image aliases and focal points, access checks.
- Updated: `GET /resolve` takes `urlAlias`; `path` is deprecated and still accepted.
- Updated: `Content` is one object schema instead of an `allOf`, every cacheable GET takes `If-None-Match`, and eztags
  fields carry `<field>_tags`.
- Added: Every operation of the contract is a method, POST, PUT, PATCH and DELETE too: a required request body is the argument after the parameters, an optional one the named argument `body`; a body is the class of its schema, written as JSON (a nil field is not sent) and sent as `application/json` with the method of the operation. Every class of `Models` has a keyword constructor.
- Added: List parameters (`style: form, explode: false`) take an array and are sent comma separated, each value percent-encoded; a `oneOf` of several shapes or a list of several types is `JSON::Any`; validation keywords are read and left to the API.
- Added: `Client#resolve(url_alias)` sends the alias as `urlAlias` and as `path`, which kernels from before `urlAlias` require; the mock of the specs expects both, and answers a POST and a DELETE with a body.
- Updated: `Models::Content` is its own class (no longer an alias of `ContentBase`), with `field_as`. Version 0.0.2 in `shard.yml` and `ExponentialCMS::VERSION`. The Contract workflow authenticates the kernel API call with the workflow token, and a run dispatched on a branch commits the regenerated client to that branch.

## 0.0.1

- Added: The Crystal client of the content REST API `/api/content/v1`, generated from the kernel's core contract
  (OpenAPI 3.1, schema da5fb4df49c5): a JSON::Serializable class for every schema, an enum for every enumeration
  (with `Unknown` for a value not known yet), and a method of `Client` for every operation.
- Added: Transport on HTTP::Client: the language and image aliases of the client, the bearer token, `If-None-Match`
  and 304, the headers of the answer in `Meta`, one exception class per error answer with the RFC 9457 problem
  details and `Retry-After`, `TransportError` below HTTP; the token never follows a redirect.
- Added: `field_as`, which reads a field of a content as a value type of the contract.
- Added: The shard `exponentialcms_client`, installed from this repository; Crystal 1.10 and later.
- Added: The example `children`, which lists the content below a location page by page.
- Added: CI validates the contract, checks that the generated client is current and formatted, runs the specs against
  a mock of the API with the current Crystal and 1.10 on Linux and macOS and the current one on Windows, and builds a
  project that takes the client as a dependency; the Contract workflow regenerates the client from the kernel's
  current contract and opens a pull request.
