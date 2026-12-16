require "spec"
require "../src/exponentialcms_client"

# The mock of the API (spec/mock_server.py), when the specs run against it: MOCK_URL=http://127.0.0.1:<port>.
MOCK_URL = ENV["MOCK_URL"]?

FIXTURES = Path[__DIR__, "fixtures"]

def mock_client(**options)
  ExponentialCMS::Client.new("#{MOCK_URL}/api/content/v1", **options)
end
