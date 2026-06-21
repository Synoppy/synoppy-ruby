# frozen_string_literal: true

require_relative "lib/synoppy"

Gem::Specification.new do |spec|
  spec.name = "synoppy"
  spec.version = Synoppy::VERSION
  spec.summary = "Official Ruby SDK for the Synoppy web-data API."
  spec.description = "Scrape, screenshot, crawl, map, extract, classify, enrich, and images — one key for the whole web."
  spec.authors = ["Saanora"]
  spec.email = ["support@synoppy.com"]
  spec.homepage = "https://synoppy.com/docs/sdks"
  spec.license = "MIT"
  spec.required_ruby_version = ">= 2.7"
  spec.files = ["lib/synoppy.rb", "README.md", "LICENSE"]
  spec.metadata = {
    "homepage_uri" => "https://synoppy.com",
    "documentation_uri" => "https://synoppy.com/docs/sdks",
    "source_code_uri" => "https://github.com/Synoppy/synoppy-ruby",
  }
end
