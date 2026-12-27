require "./spec_helper"

describe ExponentialCMS do
  it "the address of a request encodes the path and the query and adds the client defaults" do
    client = ExponentialCMS::Client.new("https://www.example.com/api/content/v1/",
      language: "ger-DE", image_aliases: "original,large")
    address = client.core.url(["content", "remote", "a b/c"], [{"lang", "eng-GB"}],
      accepts_language: true, accepts_image_aliases: true)
    address.should eq "https://www.example.com/api/content/v1/content/remote/a%20b%2Fc?lang=eng-GB&imageAliases=original%2Clarge"
  end

  it "the base URL must be an http or https address" do
    expect_raises(ArgumentError) { ExponentialCMS::Core.check_base_url("ftp://www.example.com/api") }
    expect_raises(ArgumentError) { ExponentialCMS::Core.check_base_url("not a url") }
    expect_raises(ArgumentError) { ExponentialCMS::Core.check_base_url("https://www.example.com/api?x=1") }
    ExponentialCMS::Core.check_base_url(" http://localhost:8080/api// ").should eq "http://localhost:8080/api"
  end

  it "a token with a line break is refused" do
    expect_raises(ArgumentError) do
      ExponentialCMS::Client.new("https://www.example.com/api/content/v1", bearer_token: "a\r\nX-Evil: 1")
    end
  end

  it "an error status is an error class" do
    meta = ExponentialCMS::Meta.new(404)
    ExponentialCMS::ResponseError.from_status(404, nil, "", meta).should be_a(ExponentialCMS::NotFoundError)
    ExponentialCMS::ResponseError.from_status(429, nil, "", meta).should be_a(ExponentialCMS::RateLimitedError)
    ExponentialCMS::ResponseError.from_status(502, nil, "", meta).should be_a(ExponentialCMS::ServerError)
    ExponentialCMS::ResponseError.from_status(418, nil, "", meta).should be_a(ExponentialCMS::UnexpectedStatusError)
    ExponentialCMS::ResponseError.from_status(302, nil, "", meta).should be_a(ExponentialCMS::UnexpectedStatusError)
  end

  it "the enums read the values of the API and an unknown one" do
    ExponentialCMS::Models::ProblemCode.from_json(%("not_found")).should eq ExponentialCMS::Models::ProblemCode::NotFound
    ExponentialCMS::Models::ProblemCode.from_json(%("something_new")).should eq ExponentialCMS::Models::ProblemCode::Unknown
    ExponentialCMS::Models::Sort::ClassIdentifier.to_wire.should eq "CLASS_IDENTIFIER"
    ExponentialCMS::Models::Order.from_wire("DESC").should eq ExponentialCMS::Models::Order::Desc
    ExponentialCMS::Models::ProblemCode::RateLimited.to_json.should eq %("rate_limited")
  end

  it "decodes the fixtures of the contract" do
    content = ExponentialCMS::Models::Content.from_json(File.read(FIXTURES / "content.json"))
    content.remote_id.should eq "9b47a1c2"
    content.languages.size.should eq 2

    version = ExponentialCMS::Models::Version.from_json(File.read(FIXTURES / "version.json"))
    version.graphql.schema_hash.should eq "5070c75d4671"

    page = ExponentialCMS::Models::ContentPage.from_json(File.read(FIXTURES / "page.json"))
    page.limit.should eq 2
    page.links.self_.should eq "https://www.example.com/api/content/v1/locations/2/children?limit=2"
  end

  it "a request body leaves out the fields that are nil" do
    ExponentialCMS::Models::EditorialLocationMoveRequest.new(new_parent_node_id: 2).to_json.should eq %({"newParentNodeId":2})
    ExponentialCMS::Models::EditorialLockAcquireRequest.new.to_json.should eq "{}"
  end

  it "a host that does not answer is a transport failure" do
    client = ExponentialCMS::Client.new("http://127.0.0.1:1/api/content/v1")
    error = expect_raises(ExponentialCMS::TransportError) { client.get_version }
    error.cause.should_not be_nil
  end
end

if MOCK_URL
  describe "the client against the mock of the API" do
    it "reads the version and the headers of the answer" do
      client = mock_client(language: "ger-DE")
      version = client.get_version
      version.value.api.should eq 1
      version.value.kernel.should eq "6.0.15stable"
      version.value.graphql.enabled.should be_true
      version.meta.etag.should eq %("v1")
      version.meta.cache_tags.should eq "exp-schema, c57 l59"
      version.meta.request_id.should eq "req-7"
      version.meta.rate_limit_remaining.should eq 99
      version.meta.schema_matches?.should be_true
    end

    it "lists children with the parameters and the client defaults" do
      client = mock_client(language: "ger-DE", image_aliases: "original,large", bearer_token: "expk_test")
      page = client.list_children(2, limit: 2, sort: ExponentialCMS::Models::Sort::Name, order: ExponentialCMS::Models::Order::Desc,
        class_: "article,folder", depth: 2).value
      page.items.size.should eq 2
      page.total.should eq 42
      page.next_cursor.should eq "ZXhwOjk="
      page.items[1].name.should eq "Second"
      page.links.prev.should be_nil

      item = page.items[0]
      image = item.field_as(ExponentialCMS::Models::Image, "image").not_nil!
      image.width.should eq 800
      image.variations[0].alias_.should eq "large"
      image.focal_point.not_nil!.x.should eq 50
      related = item.field_as(Array(ExponentialCMS::Models::ContentReference), "related").not_nil!
      related[0].main_location_id.should eq 62
      intro = ExponentialCMS.field_as(ExponentialCMS::Models::RichText, item, "intro").not_nil!
      intro.text.should eq "Hi"
      tag = intro.custom_tags[0]
      tag.name.should eq "factbox"
      tag.attributes[0].value.should eq "Facts"
      tag.children[0].name.should eq "note"
      tag.children[0].tag.should be_nil
      tag.children[0].text.should eq "Nested"
      item.field_as(ExponentialCMS::Models::Image, "empty").should be_nil
      item.field_as(ExponentialCMS::Models::Image, "missing").should be_nil
    end

    it "a request language replaces the client language, and a current ETag is not modified" do
      client = mock_client(language: "ger-DE")
      content = client.get_content(57, lang: "eng-GB")
      content.value.name.should eq "Hello"
      content.value.location.not_nil!.id.should eq 59

      error = expect_raises(ExponentialCMS::NotModifiedError) do
        client.get_content(57, if_none_match: content.meta.etag)
      end
      error.status.should eq 304
      error.meta.etag.should eq %("v1")
    end

    it "path parameters are percent-encoded" do
      mock_client.get_content_by_remote_id("a b/c").value.id.should eq 57
    end

    it "resolves a path, searches and reads the contract document" do
      client = mock_client
      client.resolve("/about/company").value.class_identifier.should eq "article"
      client.search("hello world", parent_location_id: 2, cursor: "ZXhwOjk=").value.items.size.should eq 2
      client.get_open_api_document.value["openapi"].as_s.should eq "3.1.0"
    end

    it "sends a list parameter comma separated" do
      mock_client.access_check(["content/read", "content/edit"]).meta.status.should eq 200
    end

    it "sends a request body as JSON with the method of the operation" do
      client = mock_client
      move = ExponentialCMS::Models::EditorialLocationMoveRequest.new(new_parent_node_id: 2)
      result = client.editorial_location_move(59, move).value
      result.status.should eq ExponentialCMS::Models::EditorialContentResultStatus::Done
      result.node_id.should eq 59
      result.version.should be_nil

      wrong = ExponentialCMS::Models::EditorialLocationMoveRequest.new(new_parent_node_id: 3)
      bad = expect_raises(ExponentialCMS::BadRequestError) { client.editorial_location_move(59, wrong) }
      bad.problem.not_nil!.code.should eq ExponentialCMS::Models::ProblemCode::BadRequest

      keep = ExponentialCMS::Models::EditorialLocationRemoveRequest.new(move_to_trash: false)
      forbidden = expect_raises(ExponentialCMS::ForbiddenError) { client.editorial_location_remove(59, body: keep) }
      forbidden.status.should eq 403
      forbidden.problem.not_nil!.code.should eq ExponentialCMS::Models::ProblemCode::Forbidden
    end

    it "sends If-Match when it is given" do
      published = mock_client.editorial_drafts_publish(57, 4, if_match: %("c57-3")).value
      published.status.should eq ExponentialCMS::Models::EditorialScheduleResultStatus::Published
      published.deferred.should be_false
    end

    it "an error answer gives its problem details" do
      client = mock_client

      error = expect_raises(ExponentialCMS::NotFoundError) { client.get_content(999) }
      error.status.should eq 404
      problem = error.problem.not_nil!
      problem.code.should eq ExponentialCMS::Models::ProblemCode::NotFound
      problem.detail.should eq "No content 999"
      problem.request_id.should eq "req-mock"

      limited = expect_raises(ExponentialCMS::RateLimitedError) { client.get_content(429) }
      limited.retry_after.should eq 30

      bad = expect_raises(ExponentialCMS::BadRequestError) { client.get_content(400) }
      bad.problem.not_nil!.code.should eq ExponentialCMS::Models::ProblemCode::Unknown

      failed = expect_raises(ExponentialCMS::ServerError) { client.get_content(502) }
      failed.problem.should be_nil
      failed.body.should eq "<h1>Bad gateway</h1>"

      invalid = expect_raises(ExponentialCMS::InvalidResponseError) { client.get_content(500) }
      invalid.cause.should be_a(JSON::ParseException)

      # The client goes on after an error answer.
      client.get_content(57, lang: "eng-GB").value.id.should eq 57
    end
  end
else
  pending "the client against the mock of the API (python3 spec/mock_server.py, then MOCK_URL)"
end
