module ExponentialCMS
  # Every error of an operation.
  #
  # An answer of the API with an error status is a `ResponseError` (one subclass per status), with the status,
  # the problem details (RFC 9457), the body and the headers. A failure below HTTP (DNS, TCP, TLS, a broken
  # answer) is a `TransportError` whose `cause` is the error of the standard library.
  class Error < Exception
  end

  # The request failed below HTTP; `cause` says why.
  class TransportError < Error
  end

  # The answer is longer than the client's `max_response_bytes`.
  class ResponseTooLargeError < Error
  end

  # An answer with an error status, or a 2xx answer that is not what the contract says.
  class ResponseError < Error
    # The HTTP status.
    getter status : Int32
    # The problem details of the answer, when it had them.
    getter problem : Models::Problem?
    # The body of the answer.
    getter body : String
    # The headers of the answer.
    getter meta : Meta

    def initialize(@status : Int32, @problem : Models::Problem?, @body : String, @meta : Meta, cause : Exception? = nil)
      super(ResponseError.describe(@status, @problem, cause), cause)
    end

    # `Retry-After` in seconds (429, 503).
    def retry_after : UInt64?
      @meta.retry_after
    end

    # The error of an answer with an error status.
    def self.from_status(status : Int32, problem : Models::Problem?, body : String, meta : Meta) : ResponseError
      if problem && problem.code.disabled?
        return DisabledError.new(status, problem, body, meta)
      end
      case status
      when 304
        NotModifiedError.new(status, problem, body, meta)
      when 400
        BadRequestError.new(status, problem, body, meta)
      when 401
        UnauthorizedError.new(status, problem, body, meta)
      when 403
        ForbiddenError.new(status, problem, body, meta)
      when 404
        NotFoundError.new(status, problem, body, meta)
      when 406
        NotAcceptableError.new(status, problem, body, meta)
      when 429
        RateLimitedError.new(status, problem, body, meta)
      when 500..599
        ServerError.new(status, problem, body, meta)
      else
        UnexpectedStatusError.new(status, problem, body, meta)
      end
    end

    def self.describe(status : Int32, problem : Models::Problem?, cause : Exception?) : String
      text = "status #{status}"
      if problem
        text += ": #{problem.title}"
        if detail = problem.detail
          text += " (#{detail})"
        end
      elsif cause
        text += ": #{cause.message}"
      end
      text
    end
  end

  # 304: the ETag given as `if_none_match` is current; `meta.etag` is it.
  class NotModifiedError < ResponseError
  end

  # 400: a parameter is not valid.
  class BadRequestError < ResponseError
  end

  # 401: the key or token is not valid.
  class UnauthorizedError < ResponseError
  end

  # 403: not allowed for this user.
  class ForbiddenError < ResponseError
  end

  # 404: not there, or not readable by this user.
  class NotFoundError < ResponseError
  end

  # 406: the API cannot answer in JSON.
  class NotAcceptableError < ResponseError
  end

  # 429: over the rate limit; `retry_after` says when to try again.
  class RateLimitedError < ResponseError
  end

  # The API is switched off on the installation (problem code `disabled`).
  class DisabledError < ResponseError
  end

  # 5xx: the installation failed.
  class ServerError < ResponseError
  end

  # Any other status that is not 2xx, a redirect among them.
  class UnexpectedStatusError < ResponseError
  end

  # A 2xx answer that is not what the contract says; `cause` is the error of the JSON reader.
  class InvalidResponseError < ResponseError
  end
end
