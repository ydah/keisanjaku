# frozen_string_literal: true

require_relative "lib/keisanjaku/version"

Gem::Specification.new do |spec|
  spec.name = "keisanjaku"
  spec.version = Keisanjaku::VERSION
  spec.authors = ["Yudai Takada"]
  spec.email = ["t.yudai92@gmail.com"]

  spec.summary = "A terminal slide rule simulator."
  spec.description = "keisanjaku is a Ruby terminal slide rule simulator with sandbox, demo, and drill modes."
  spec.homepage = "https://rubygems.org/gems/keisanjaku"
  spec.license = "MIT"
  spec.required_ruby_version = ">= 3.0"

  spec.metadata = {
    "homepage_uri" => spec.homepage,
    "rubygems_mfa_required" => "true"
  }

  spec.files = Dir.chdir(__dir__) do
    Dir[
      "LICENSE.txt",
      "README.md",
      "exe/keisanjaku",
      "lib/**/*.rb"
    ].select { |path| File.file?(path) }
  end
  spec.bindir = "exe"
  spec.executables = spec.files.grep(%r{\Aexe/}) { |path| File.basename(path) }
  spec.require_paths = ["lib"]
end
