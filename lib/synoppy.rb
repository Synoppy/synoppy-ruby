# frozen_string_literal: true

require "net/http"
require "json"
require "uri"

# Official Ruby SDK for the Synoppy web-data API.
module Synoppy
  VERSION = "1.0.0"
  DEFAULT_BASE_URL = "https://synoppy.com"

  # Raised when the API returns an error response.
  class Error < StandardError
    attr_reader :code, :status

    def initialize(message, code, status)
      super(message)
      @code = code
      @status = status
    end
  end

  class Client
    def initialize(api_key:, base_url: DEFAULT_BASE_URL, timeout: 60)
      raise ArgumentError, "api_key is required" if api_key.nil? || api_key.empty?

      @api_key = api_key
      @base_url = base_url.sub(%r{/+\z}, "")
      @timeout = timeout
    end

    # Read a URL -> clean markdown / HTML / text.
    #
    # formats          : array of "markdown" | "html" | "text"
    # only_main_content: strip nav/boilerplate (boolean)
    # timeout_ms       : per-request fetch budget in ms
    # render           : true | false | "auto" — run a headless browser before scraping
    # wait_ms          : extra wait after load (ms) before capture
    #
    # Returns { success, metadata { title, description, language, siteName, author,
    # ogImage, sourceUrl, statusCode, wordCount, fetchedAt, rendered, bytesIn },
    # markdown?, html?, text?, renderMs?, latencyMs, creditsUsed, creditsRemaining }.
    def read(url, formats: nil, only_main_content: nil, timeout_ms: nil, render: nil, wait_ms: nil)
      body = { url: url }
      body[:formats] = formats unless formats.nil?
      body[:onlyMainContent] = only_main_content unless only_main_content.nil?
      body[:timeoutMs] = timeout_ms unless timeout_ms.nil?
      body[:render] = render unless render.nil?
      body[:waitMs] = wait_ms unless wait_ms.nil?
      request("/api/scrape", body)
    end
    alias scrape read

    # Capture a full PNG screenshot of a URL (returned as a data URL).
    #
    # full_page : capture the entire scrollable page (boolean)
    # wait_ms   : extra wait after load (ms) before capture
    # timeout_ms: per-request budget in ms
    #
    # Returns { success, screenshot (PNG data URL), sourceUrl, statusCode, fullPage,
    # latencyMs, creditsUsed, creditsRemaining }. May 503 RENDER_UNAVAILABLE.
    def screenshot(url, full_page: nil, wait_ms: nil, timeout_ms: nil)
      body = { url: url }
      body[:fullPage] = full_page unless full_page.nil?
      body[:waitMs] = wait_ms unless wait_ms.nil?
      body[:timeoutMs] = timeout_ms unless timeout_ms.nil?
      request("/api/screenshot", body)
    end

    # Crawl a site -> one clean page per URL discovered (requires a key).
    #
    # limit: number of pages to crawl (1-25).
    #
    # Returns { success, domain, discovered, count,
    # pages:[{ url, title, markdown, words }], credits, latencyMs,
    # creditsUsed, creditsRemaining }.
    def crawl(url, limit: nil)
      body = { url: url }
      body[:limit] = limit unless limit.nil?
      request("/api/crawl", body)
    end

    # Discover every URL on a domain.
    #
    # Returns { success, domain, urls: string[], count,
    # source: "sitemap" | "links", latencyMs, creditsUsed, creditsRemaining }.
    def map(url)
      request("/api/map", { url: url })
    end
    alias sitemap map

    # AI-structured JSON extraction (requires a key).
    #
    # prompt: natural-language instruction describing the JSON to return.
    #         `instruction:` is accepted as an alias for `prompt:`.
    #
    # Returns { success, url, model, data, metadata, truncated,
    # usage:{ inputTokens, outputTokens }, latencyMs, creditsUsed, creditsRemaining }.
    def extract(url, prompt: nil, instruction: nil)
      body = { url: url }
      prompt ||= instruction
      body[:prompt] = prompt unless prompt.nil?
      request("/api/extract", body)
    end

    # Classify a company by industry or your own labels (requires a key).
    #
    # labels: optional array of custom labels. When omitted, returns the default
    #   industry taxonomy { industry, naics_code, naics_title, naics_sector,
    #   naics_sector_title, naics_valid, sic_code, sic_title, sic_division,
    #   sic_division_title, sic_valid, categories, confidence }.
    #   When provided, returns { label, matched, confidence, reasoning }.
    #
    # Plus creditsUsed / creditsRemaining at the top level.
    def classify(url, labels: nil)
      body = { url: url }
      body[:labels] = labels unless labels.nil?
      request("/api/classify", body)
    end

    # Resolve a brand into a full profile. Accepts a url:, a domain:, or an
    # email: (a work email is mapped to its domain). Provide exactly one.
    #
    # Returns { success, domain, name, description, logo, colors: string[],
    # fonts: string[], address, socials:[{ label, url }], bytesIn, latencyMs,
    # creditsUsed, creditsRemaining }.
    def enrich(url = nil, domain: nil, email: nil)
      body = {}
      body[:url] = url unless url.nil?
      body[:domain] = domain unless domain.nil?
      body[:email] = email unless email.nil?
      if body.empty?
        raise ArgumentError, "one of url, domain:, or email: is required"
      end

      request("/api/brand", body)
    end
    alias brand enrich

    # Pull every image off a page.
    #
    # Returns { success, url, count,
    # images:[{ src, alt, width, height }], bytesIn, latencyMs,
    # creditsUsed, creditsRemaining }.
    def images(url)
      request("/api/images", { url: url })
    end

    # Take actions on a page (click, type, navigate). Coming soon —
    # /api/act is not live yet.
    def act(*)
      raise NotImplementedError, "act is coming soon — /api/act is not live yet"
    end

    private

    def request(path, body)
      uri = URI("#{@base_url}#{path}")
      http = Net::HTTP.new(uri.host, uri.port)
      http.use_ssl = uri.scheme == "https"
      http.read_timeout = @timeout
      req = Net::HTTP::Post.new(uri)
      req["Authorization"] = "Bearer #{@api_key}"
      req["Content-Type"] = "application/json"
      req["User-Agent"] = "synoppy-ruby/#{VERSION}"
      req.body = JSON.generate(body)

      res = http.request(req)
      data = begin
        JSON.parse(res.body)
      rescue StandardError
        {}
      end

      unless res.is_a?(Net::HTTPSuccess) && data["success"] != false
        raise Error.new(data["error"] || "HTTP #{res.code}", data["code"] || "ERROR", res.code.to_i)
      end

      data
    end
  end
end
