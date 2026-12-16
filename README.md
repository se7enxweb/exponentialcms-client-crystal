# exponentialcms-client (Crystal)

The Crystal client of the [Exponential](https://github.com/se7enxweb/exponential) content REST API
(`/api/content/v1`), generated from the kernel's headless contract: the OpenAPI 3.1 document every installation serves
at `/api/openapi.json` and the kernel keeps as `share/api/exponential-core.openapi.json` (copied to `schema/`, with
its source commit and schema hash in `schema/SOURCE.json`).

A shard on the standard library alone: `HTTP::Client` for the requests (TLS through OpenSSL), `JSON::Serializable`
classes for the answers, one exception class per error answer with the RFC 9457 problem details, and no dependencies.

Nothing in `src/exponentialcms_client/models.cr` and `src/exponentialcms_client/operations.cr` is written by hand:
`scripts/generate.sh` generates them from the contract, and CI fails when the committed code differs from what the
contract generates. The Contract workflow takes the kernel's current contract every day, validates it as OpenAPI 3.1,
regenerates the client and opens a pull request.

## Install

Crystal 1.10 and later are supported; CI tests the current release and 1.10 on Linux and macOS, and the current
release on Windows. Shards are installed straight from this repository; add to your `shard.yml`:

```yaml
dependencies:
  exponentialcms_client:
    github: se7enxweb/exponentialcms-client-crystal
    version: ~> 0.0.1
```

and run `shards install`.

## Use

```crystal
require "exponentialcms_client"

client = ExponentialCMS::Client.new("https://www.example.com/api/content/v1",
  language: "eng-GB", bearer_token: ENV["EXPONENTIAL_API_KEY"]?)

page = client.list_children(2, limit: 10, sort: ExponentialCMS::Models::Sort::Published)
page.value.items.each do |item|
  puts "#{item.id} #{item.name} (#{item.class_identifier})"
  if image = item.field_as(ExponentialCMS::Models::Image, "image")
    puts "  image #{image.url}"
  end
end

begin
  puts client.get_content(57).value.name
rescue ExponentialCMS::NotFoundError
  puts "not there, or not readable"
end
```

- Every operation of the contract is a method of `Client`: the required parameters are positional arguments, the
  optional ones named arguments that default to nil: `limit`, `offset`, `cursor`, `sort`, `order`, `lang`,
  `image_aliases`, `if_none_match` ... Names are the contract's in snake_case; a name that is a keyword of Crystal
  gets a trailing underscore (`class_:` for the class filter, `alias_`, `self_`, `next_`).
- A method gives a `Response(T)`: `value` (a class of `ExponentialCMS::Models`) and `meta` (`ETag`,
  `X-Exponential-Schema`, `X-Exponential-Cache-Tags`, `X-Request-Id`, `X-RateLimit-Remaining`, `Retry-After`).
- `Client.new` takes the base URL and named settings: the language and image aliases every request reads unless it
  sets its own, the bearer token (a personal API key `expk_...` or an OAuth2 access token; without one the requests
  run as the anonymous user), the user agent, a TLS context of your own, the timeouts and the longest answer.
- An error answer raises a subclass of `ExponentialCMS::ResponseError`: `NotFoundError`, `UnauthorizedError`,
  `ForbiddenError`, `BadRequestError`, `RateLimitedError`, `DisabledError`, `ServerError`, `NotModifiedError` (304
  to `if_none_match`) ...; each has `status`, `problem` (`code`, `title`, `detail`, `request_id`),
  `retry_after`, `body` and `meta`. A 2xx answer that is not what the contract says is an `InvalidResponseError`,
  a failure below HTTP a `TransportError` (its `cause` is the error of the standard library). All are
  `ExponentialCMS::Error`s.
- `HTTP::Client` does not follow redirects, so the bearer token never goes to another host: a 3xx is an
  `UnexpectedStatusError`.
- The fields of a content are a `JSON::Any` keyed by the attribute identifier; `content.field_as(T, name)` reads one
  as a value type of the contract (`Models::Image`, `Models::RichText`, `Models::Price`,
  `Array(Models::ContentReference)` ...) or any type that reads JSON, and gives nil when the field is missing or null.
  A value of an enum the client does not know yet is `Unknown`.
- A `Client` keeps one connection and is not safe to use from several fibers at once; give each fiber its own.

The example lists the content below a location, page by page:

```sh
crystal run examples/children.cr -- https://www.example.com/api/content/v1 2 eng-GB
```

Every answer carries the server's schema hash (`X-Exponential-Schema`); `meta.schema_matches?` compares it with
`ExponentialCMS::SCHEMA_HASH`, the hash this client was generated from, to know when the client should be
regenerated.

## Tests

`crystal spec` runs the unit specs and the decoding of the fixtures. The client specs run against a mock of the API:

```sh
python3 spec/mock_server.py mock-port.txt &
MOCK_URL=http://127.0.0.1:$(cat mock-port.txt) crystal spec
```

CI runs them with the current Crystal and 1.10 on Linux and macOS and the current one on Windows, runs the example
against the mock, checks `crystal tool format` and the documentation, and builds a project that takes the client as
a dependency in its `shard.yml`.

## Your own classes

This client covers the kernel's core contract: the operations and value types every installation has. A class's
content comes as `Content` with its fields as JSON values. For typed classes of your site's own classes, point the
generator at its document: `scripts/generate.sh` with `schema/exponential-core.openapi.json` replaced by
`https://www.example.com/api/openapi.json`.

## Other clients

The same contract, generated for other platforms. The contract itself is described in the
[headless guides](https://github.com/se7enxweb/exponential/tree/main/doc/eng-us/headless) and on
[eZpedia](https://ezpedia.exponential.earth/en/exp/headless).

- Go: [github.com/se7enxweb/exponentialcms-client-go](https://pkg.go.dev/github.com/se7enxweb/exponentialcms-client-go)
- TypeScript: [@exponentialcms/client-typescript](https://www.npmjs.com/package/@exponentialcms/client-typescript) on npm
- Python: [exponentialcms-client](https://pypi.org/project/exponentialcms-client/) on PyPI
- Dart and Flutter: [exponentialcms_client](https://pub.dev/packages/exponentialcms_client) on pub.dev
- PHP: [se7enxweb/exponentialcms-client-php](https://packagist.org/packages/se7enxweb/exponentialcms-client-php) on Packagist
- Swift and Objective-C: [exponentialcms-client-swift](https://swiftpackageindex.com/se7enxweb/exponentialcms-client-swift) for Swift Package Manager
- C++/Qt (KDE): [exponentialcms-client-qt](https://github.com/se7enxweb/exponentialcms-client-qt)
- Vala/GObject (GNOME): [exponentialcms-client-vala](https://github.com/se7enxweb/exponentialcms-client-vala)
- Haiku: [exponentialcms-client-haiku](https://github.com/se7enxweb/exponentialcms-client-haiku), native C++ on the Network Kit
- Amiga: [exponentialcms-client-amiga](https://github.com/se7enxweb/exponentialcms-client-amiga), AmigaOS 3.x, 4.x and MorphOS
- Zig: [exponentialcms-client-zig](https://github.com/se7enxweb/exponentialcms-client-zig), native on std.http.Client and std.json
- A Flutter reader app built on the Dart client: [exponentialcms-example-flutter](https://github.com/se7enxweb/exponentialcms-example-flutter)
## Versions

The first version is 0.0.1 (`version` in `shard.yml`). A version is a tag `v<version>` on `main` with a GitHub
release; a published version is never changed or replaced. The oldest supported Crystal release moves up only in a
new version.

## Licensing

MIT OR LGPL-2.1-or-later OR GPL-2.0-or-later, at your choice. See [LICENSING.md](LICENSING.md).
