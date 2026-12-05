# frozen_string_literal: true

require "formulary"
require "open3"
require "rbconfig"
require "tmpdir"

install_body = <<~'RUBY'
  def install
    preset = if OS.mac?
      "metal"
    else
      "cpu"
    end
    system "build", preset if build.head?
  end
RUBY
expected_install = install_body.lines.map { |line| "  #{line}" }.join

upstream = <<~RUBY
  class Ollama < Formula
    url "https://example.com/ollama-1.0.tar.gz"

  #{expected_install.chomp}

    service do
      run ["/usr/bin/ollama", "serve"]
      environment_variables OLLAMA_HOST: "127.0.0.1", OLLAMA_MODELS: "/models"
    end
  end
RUBY

Dir.mktmpdir do |dir|
  upstream_path = Pathname(dir)/"upstream.rb"
  output_path = Pathname(dir)/"ollama.rb"
  upstream_path.write(upstream)
  path = [File.dirname(RbConfig.ruby), ENV.fetch("PATH")].join(File::PATH_SEPARATOR)
  stdout, stderr, status = Open3.capture3(
    { "PATH" => path },
    RbConfig.ruby, File.join(__dir__, "local_infuse.rb"), File.expand_path("../Infusions/ollama.rb", __dir__),
    "--upstream-formula", upstream_path.to_s, "--output", output_path.to_s,
  )
  abort(stdout + stderr) unless status.success?

  generated = output_path.read
  abort("Expected install to remain intact") unless generated.include?(expected_install)
  abort("Expected one service declaration") unless generated.scan(/^\s*service do$/).one?

  loader = Formulary::FormulaContentsLoader.new("ollama", output_path, generated, tap: Tap.fetch("minacle/infusions"))
  service = loader.get_formula(:stable).service.to_hash
  abort("Expected the upstream run directive") unless service[:run] == ["/usr/bin/ollama", "serve"]

  expected_env = {
    OLLAMA_FLASH_ATTENTION: "1",
    OLLAMA_HOST:            "0.0.0.0",
    OLLAMA_KV_CACHE_TYPE:   "q8_0",
    OLLAMA_MODELS:          "/models",
  }
  abort("Unexpected service environment: #{service[:environment_variables].inspect}") unless
    service[:environment_variables] == expected_env
end
