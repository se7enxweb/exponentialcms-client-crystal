# The Crystal client of the Exponential content REST API (`/api/content/v1`), generated from the kernel's
# headless contract (OpenAPI 3.1, `schema/exponential-core.openapi.json`).
#
# ```
# require "exponentialcms_client"
#
# client = ExponentialCMS::Client.new("https://www.example.com/api/content/v1", language: "eng-GB")
# page = client.list_children(2, limit: 10, sort: ExponentialCMS::Models::Sort::Published)
# page.value.items.each { |item| puts "#{item.id} #{item.name}" }
# ```
require "http/client"
require "json"
require "uri"

module ExponentialCMS
  # The version of this client.
  VERSION = "0.0.2"

  # The `User-Agent` of every request unless the client sets another.
  DEFAULT_USER_AGENT = "exponentialcms-client-crystal/#{VERSION}"
end

require "./exponentialcms_client/models"
require "./exponentialcms_client/errors"
require "./exponentialcms_client/transport"
require "./exponentialcms_client/client"
require "./exponentialcms_client/operations"
require "./exponentialcms_client/content"

module ExponentialCMS
  # The schema hash of the contract this client was generated from; compare `Meta#schema_matches?`.
  SCHEMA_HASH = Models::SCHEMA_HASH

  # Reads the field *name* of a content as a value type of the contract (`Models::Image`, `Models::RichText`,
  # `Array(Models::ContentReference)` ...) or any type that reads JSON; nil when the content has no such field or
  # it is null. Raises `JSON::ParseException` when the field is not a *type*.
  def self.field_as(type : T.class, content : Models::Content | Models::ContentBase, name : String) : T? forall T
    fields = content.fields.as_h?
    return nil if fields.nil?
    value = fields[name]?
    return nil if value.nil? || value.raw.nil?
    type.from_json(value.to_json)
  end
end
