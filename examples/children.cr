# Lists the content below a location, page by page.
#
# ```text
# crystal run examples/children.cr -- https://www.example.com/api/content/v1 [location id, default 2] [language]
# ```
#
# A key in `EXPONENTIAL_API_KEY` is sent as the bearer token; without one the requests run as the anonymous user.
require "../src/exponentialcms_client"

if ARGV.empty?
  STDERR.puts "usage: children <base url> [location id] [language]"
  exit 2
end

client = ExponentialCMS::Client.new(ARGV[0], language: ARGV[2]?, bearer_token: ENV["EXPONENTIAL_API_KEY"]?)
location = (ARGV[1]? || "2").to_i64
cursor = nil
begin
  loop do
    page = client.list_children(location, limit: 50, cursor: cursor).value
    page.items.each { |item| puts "#{item.id} #{item.name} (#{item.class_identifier})" }
    cursor = page.next_cursor
    break if cursor.nil?
  end
rescue ex : ExponentialCMS::ResponseError
  problem = ex.problem
  STDERR.puts "#{ex.class.name}: status #{ex.status}#{problem ? " #{problem.title} (#{problem.detail})" : ""}"
  exit 1
rescue ex : ExponentialCMS::Error
  STDERR.puts "#{ex.class.name}: #{ex.message}"
  exit 1
end
