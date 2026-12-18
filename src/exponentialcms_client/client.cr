module ExponentialCMS
  # The client of an installation's content REST API (`https://www.example.com/api/content/v1`).
  #
  # The operations of the contract are its methods (`operations.cr`, generated). A client keeps one connection;
  # it is not safe to use from several fibers at once: give each fiber its own client.
  class Client
    # The settings and the connection.
    getter core : Core

    # A client of the API at *base_url*.
    #
    # - *language*: the translation every content operation reads (`lang`, `eng-GB`) unless a request sets its
    #   own; default: the siteaccess languages in order.
    # - *image_aliases*: the image aliases every image field lists (`imageAliases`, comma separated) unless a
    #   request sets its own.
    # - *bearer_token*: a personal API key (`expk_...`, scope `read` or `graphql:read`) or an OAuth2 access
    #   token, sent as `Authorization: Bearer <token>`. Without one the requests run as the anonymous user.
    # - *user_agent*: the `User-Agent` of every request.
    # - *tls*: an `OpenSSL::SSL::Context::Client` of your own (certificates), as `HTTP::Client` takes it.
    # - *connect_timeout*, *read_timeout*: the timeouts of `HTTP::Client`.
    # - *max_response_bytes*: the longest answer read.
    #
    # Raises `ArgumentError` when *base_url* is not an http or https address with a host and without a query.
    def initialize(base_url : String, *, language : String? = nil, image_aliases : String? = nil,
                   bearer_token : String? = nil, user_agent : String = DEFAULT_USER_AGENT,
                   tls : HTTP::Client::TLSContext = nil, connect_timeout : Time::Span? = nil,
                   read_timeout : Time::Span? = nil, max_response_bytes : Int64 = Core::DEFAULT_MAX_RESPONSE_BYTES)
      @core = Core.new(base_url, language, image_aliases, bearer_token, user_agent, max_response_bytes, tls,
        connect_timeout, read_timeout)
    end

    # Closes the connection; a later request opens a new one.
    def close : Nil
      @core.close
    end

    # The content at the URL alias *url_alias* (`/about-us`; `/` is the root of the siteaccess), with the options
    # of `#resolve_path`. The alias is sent as `urlAlias` and as `path`: a current kernel takes `urlAlias` when
    # both are there, and an older one, which asks for `path`, still answers.
    def resolve(url_alias : String, *, lang : String? = nil, image_aliases : String? = nil,
                if_none_match : String? = nil) : Response(Models::Content)
      resolve_path(url_alias: url_alias, path: url_alias, lang: lang, image_aliases: image_aliases,
        if_none_match: if_none_match)
    end
  end
end
