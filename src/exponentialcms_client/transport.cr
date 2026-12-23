module ExponentialCMS
  # The headers of an answer.
  struct Meta
    # The HTTP status.
    getter status : Int32
    # `ETag`: give it as `if_none_match` to get a `NotModifiedError` while it is current.
    getter etag : String?
    # `X-Exponential-Schema`: the schema hash of the contract the answer follows.
    getter schema_hash : String?
    # `X-Exponential-Cache-Tags`: the cache tags of the answer, for purging.
    getter cache_tags : String?
    # `X-Request-Id`: the id the installation logged the request with.
    getter request_id : String?
    # `X-RateLimit-Remaining`.
    getter rate_limit_remaining : UInt64?
    # `Retry-After`, in seconds.
    getter retry_after : UInt64?

    def initialize(@status : Int32, @etag : String? = nil, @schema_hash : String? = nil, @cache_tags : String? = nil,
                   @request_id : String? = nil, @rate_limit_remaining : UInt64? = nil, @retry_after : UInt64? = nil)
    end

    # The headers of *response*.
    def self.from(response : HTTP::Client::Response) : Meta
      headers = response.headers
      new(
        response.status_code,
        etag: headers["ETag"]?.try(&.strip),
        schema_hash: headers["X-Exponential-Schema"]?.try(&.strip),
        cache_tags: headers["X-Exponential-Cache-Tags"]?.try(&.strip),
        request_id: headers["X-Request-Id"]?.try(&.strip),
        rate_limit_remaining: headers["X-RateLimit-Remaining"]?.try(&.strip.to_u64?),
        retry_after: headers["Retry-After"]?.try(&.strip.to_u64?),
      )
    end

    # Whether the answer follows the contract this client was generated from (`SCHEMA_HASH`); nil when the
    # answer has no `X-Exponential-Schema`.
    def schema_matches? : Bool?
      hash = @schema_hash
      hash.nil? ? nil : hash == Models::SCHEMA_HASH
    end
  end

  # The value of an answer and its headers.
  struct Response(T)
    # The answer, as the type of the contract.
    getter value : T
    # The headers of the answer.
    getter meta : Meta

    def initialize(@value : T, @meta : Meta)
    end
  end

  # The settings and the connection of a `Client`: the address and headers of a request, the exchange on
  # HTTP::Client and the reading of the answer.
  class Core
    # The answers read at most, in bytes, unless the client sets another limit.
    DEFAULT_MAX_RESPONSE_BYTES = 64_i64 * 1024 * 1024

    # The API of the installation, without trailing slashes.
    getter base_url : String
    getter language : String?
    getter image_aliases : String?
    getter user_agent : String
    getter max_response_bytes : Int64
    # The HTTP::Client the requests are sent with.
    getter http : HTTP::Client

    @authorization : String?
    @base_path : String

    def initialize(base_url : String, language : String?, image_aliases : String?, bearer_token : String?,
                   @user_agent : String, @max_response_bytes : Int64, tls : HTTP::Client::TLSContext,
                   connect_timeout : Time::Span?, read_timeout : Time::Span?)
      @base_url = Core.check_base_url(base_url)
      @language = Core.non_empty(language)
      @image_aliases = Core.non_empty(image_aliases)
      token = Core.non_empty(bearer_token)
      @authorization = token ? "Bearer #{token}" : nil
      Core.check_header_value(@authorization || "", "bearer_token")
      Core.check_header_value(@user_agent, "user_agent")
      uri = URI.parse(@base_url)
      @base_path = uri.path
      @http = HTTP::Client.new(uri, tls: tls)
      if span = connect_timeout
        @http.connect_timeout = span
      end
      if span = read_timeout
        @http.read_timeout = span
      end
    end

    # Closes the connection.
    def close : Nil
      @http.close
    end

    # The address of a request: the base URL, the path segments (each percent-encoded) and the query, with the
    # client's language and image aliases when the operation takes them and the request sets none.
    def url(segments : Array(String), query : Array({String, String}), accepts_language : Bool = false,
            accepts_image_aliases : Bool = false, encoded : Array(String) = [] of String) : String
      @base_url + suffix(segments, query, accepts_language, accepts_image_aliases, encoded)
    end

    # Sends a request and reads its answer as a *type*. *method* is the HTTP method, *body* the JSON text of the
    # request body (sent as `application/json`) and *encoded* the names of the query pairs whose value is
    # percent-encoded already (a list parameter: its values comma separated).
    def execute(type : T.class, operation : String, segments : Array(String), query : Array({String, String}), *,
                if_none_match : String?, accepts_language : Bool, accepts_image_aliases : Bool,
                if_match : String? = nil,
                method : String = "GET", body request_body : String? = nil,
                encoded : Array(String) = [] of String) : Response(T) forall T
      target = @base_path + suffix(segments, query, accepts_language, accepts_image_aliases, encoded)
      headers = HTTP::Headers{
        "Accept"     => "application/json, application/problem+json",
        "User-Agent" => @user_agent,
      }
      headers["Content-Type"] = "application/json" if request_body
      # The token goes to the host of the base URL only: HTTP::Client does not follow redirects, so a 3xx is an
      # UnexpectedStatusError and the token never reaches another host.
      if authorization = @authorization
        headers["Authorization"] = authorization
      end
      if etag = Core.non_empty(if_none_match)
        Core.check_header_value(etag, "if_none_match")
        headers["If-None-Match"] = etag
      end
      # If-Match: the ETag a write is about; 412 when it changed since
      if etag = Core.non_empty(if_match)
        Core.check_header_value(etag, "if_match")
        headers["If-Match"] = etag
      end

      meta = Meta.new(0)
      body = ""
      begin
        @http.exec(method, target, headers: headers, body: request_body) do |response|
          meta = Meta.from(response)
          body = read_body(response)
        end
      rescue ex : Error
        raise ex
      rescue ex
        @http.close
        raise TransportError.new("#{operation}: #{ex.message}", cause: ex)
      end

      if meta.status.in?(200..299)
        begin
          return Response(T).new(type.from_json(body), meta)
        rescue ex : JSON::ParseException
          raise InvalidResponseError.new(meta.status, nil, body, meta, ex)
        end
      end
      problem = meta.status == 304 ? nil : Core.problem(body)
      raise ResponseError.from_status(meta.status, problem, body, meta)
    end

    # The problem details in *body*, nil when it has none.
    def self.problem(body : String) : Models::Problem?
      Models::Problem.from_json(body)
    rescue JSON::ParseException
      nil
    end

    # The base URL without trailing slashes; an ArgumentError when it is not an http or https address with a host
    # and without a query or fragment.
    def self.check_base_url(raw : String) : String
      text = raw.strip
      uri = begin
        URI.parse(text)
      rescue URI::Error
        raise ArgumentError.new("the base URL #{text.inspect} is not an http or https address")
      end
      scheme = uri.scheme.try(&.downcase)
      host = uri.host || ""
      unless scheme.in?("http", "https") && !host.empty? && uri.query.nil? && uri.fragment.nil?
        raise ArgumentError.new("the base URL #{text.inspect} is not an http or https address without a query")
      end
      text.rstrip('/')
    end

    # Percent-encodes everything but the unreserved characters of RFC 3986.
    def self.percent_encode(text : String) : String
      String.build do |io|
        text.each_byte do |byte|
          char = byte.unsafe_chr
          if char.ascii_alphanumeric? || char.in?('-', '.', '_', '~')
            io << char
          else
            io << '%' << HEX[byte >> 4] << HEX[byte & 15]
          end
        end
      end
    end

    # *value* without surrounding white space; nil when that leaves nothing.
    def self.non_empty(value : String?) : String?
      return nil if value.nil?
      text = value.strip
      text.empty? ? nil : text
    end

    def self.check_header_value(value : String, name : String) : Nil
      if value.includes?('\r') || value.includes?('\n') || value.includes?('\0')
        raise ArgumentError.new("#{name} is not a valid header value")
      end
    end

    private HEX = "0123456789ABCDEF"

    private def suffix(segments : Array(String), query : Array({String, String}), accepts_language : Bool,
                       accepts_image_aliases : Bool, encoded : Array(String)) : String
      pairs = query.dup
      if accepts_language && (language = @language) && pairs.none? { |pair| pair[0] == "lang" }
        pairs << {"lang", language}
      end
      if accepts_image_aliases && (aliases = @image_aliases) && pairs.none? { |pair| pair[0] == "imageAliases" }
        pairs << {"imageAliases", aliases}
      end
      String.build do |io|
        segments.each { |segment| io << '/' << Core.percent_encode(segment) }
        pairs.each_with_index do |(name, value), index|
          text = encoded.includes?(name) ? value : Core.percent_encode(value)
          io << (index == 0 ? '?' : '&') << Core.percent_encode(name) << '=' << text
        end
      end
    end

    private def read_body(response : HTTP::Client::Response) : String
      io = response.body_io?
      return "" if io.nil?
      buffer = IO::Memory.new
      copied = IO.copy(io, buffer, @max_response_bytes + 1)
      if copied > @max_response_bytes
        raise ResponseTooLargeError.new("the answer is longer than #{@max_response_bytes} bytes")
      end
      buffer.to_s
    end
  end
end
