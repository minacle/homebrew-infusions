# frozen_string_literal: true

infusion "Ollama" do
  after :service do
    upstream_env = to_hash.fetch(:environment_variables, {})
    environment_variables upstream_env.merge(
      OLLAMA_FLASH_ATTENTION: "1",
      OLLAMA_HOST:            "0.0.0.0",
      OLLAMA_KV_CACHE_TYPE:   "q8_0",
    )
  end
end
