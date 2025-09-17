defmodule Barrage.CredentialFetcher do
  @moduledoc """
  Fetches and analyzes exposed credential files and configuration data.
  Only fetches publicly accessible files for authorized security testing.
  """

  alias Barrage.HttpClient

  @type credential_data :: %{
          file_path: String.t(),
          file_type: atom(),
          content: String.t(),
          extracted_secrets: list(String.t()),
          analysis: map(),
          risk_level: atom()
        }

  @spec fetch_and_analyze(String.t(), map()) :: {:ok, credential_data()} | {:error, any()}
  def fetch_and_analyze(url, config) do
    case HttpClient.get(url, config) do
      {:ok, response} when response.status_code == 200 ->
        file_type = detect_file_type(url)
        content = response.body || ""

        case analyze_content(content, file_type, url) do
          {:ok, analysis} ->
            credential_data = %{
              file_path: url,
              file_type: file_type,
              # Limit content size
              content: String.slice(content, 0, 10000),
              extracted_secrets: analysis.secrets,
              analysis: analysis.detailed_analysis,
              risk_level: determine_risk_level(analysis.secrets)
            }

            {:ok, credential_data}

          {:error, reason} ->
            {:error, reason}
        end

      {:ok, response} ->
        {:error, "File not accessible (status: #{response.status_code})"}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @spec batch_fetch_credentials(list(String.t()), map()) :: list(credential_data())
  def batch_fetch_credentials(urls, config) do
    urls
    |> Task.async_stream(
      fn url -> fetch_and_analyze(url, config) end,
      max_concurrency: 5,
      timeout: 30_000
    )
    |> Enum.reduce([], fn
      {:ok, {:ok, credential_data}}, acc -> [credential_data | acc]
      _, acc -> acc
    end)
  end

  defp detect_file_type(url) do
    url_lower = String.downcase(url)

    cond do
      String.contains?(url_lower, ".env") -> :env_file
      String.contains?(url_lower, "wp-config") -> :wp_config
      String.contains?(url_lower, "database.yml") -> :database_config
      String.contains?(url_lower, "config.php") -> :php_config
      String.contains?(url_lower, "settings.py") -> :django_settings
      String.contains?(url_lower, ".ini") -> :ini_file
      String.contains?(url_lower, ".json") -> :json_config
      String.contains?(url_lower, ".xml") -> :xml_config
      String.contains?(url_lower, ".yml") or String.contains?(url_lower, ".yaml") -> :yaml_config
      String.contains?(url_lower, ".properties") -> :properties_file
      String.contains?(url_lower, "web.config") -> :web_config
      String.contains?(url_lower, ".htaccess") -> :htaccess
      String.contains?(url_lower, ".git/config") -> :git_config
      String.contains?(url_lower, "composer.json") -> :composer_config
      String.contains?(url_lower, "package.json") -> :package_config
      true -> :unknown
    end
  end

  defp analyze_content(content, file_type, url) do
    try do
      secrets = extract_secrets(content, file_type)
      detailed_analysis = perform_detailed_analysis(content, file_type, url)

      {:ok,
       %{
         secrets: secrets,
         detailed_analysis: detailed_analysis
       }}
    rescue
      e -> {:error, "Analysis failed: #{inspect(e)}"}
    end
  end

  defp extract_secrets(content, file_type) do
    base_patterns = [
      # Database credentials
      {~r/(?:mysql|postgres|mongodb):\/\/([^:]+):([^@]+)@([^\/\s]+)/i,
       "Database Connection String"},
      {~r/DB_PASSWORD\s*[=:]\s*["']?([^"'\s\n]+)["']?/i, "Database Password"},
      {~r/DATABASE_PASSWORD\s*[=:]\s*["']?([^"'\s\n]+)["']?/i, "Database Password"},
      {~r/DB_USER\s*[=:]\s*["']?([^"'\s\n]+)["']?/i, "Database User"},
      {~r/DATABASE_USER\s*[=:]\s*["']?([^"'\s\n]+)["']?/i, "Database User"},

      # API Keys and Secrets
      {~r/API_KEY\s*[=:]\s*["']?([^"'\s\n]+)["']?/i, "API Key"},
      {~r/SECRET_KEY\s*[=:]\s*["']?([^"'\s\n]+)["']?/i, "Secret Key"},
      {~r/ACCESS_TOKEN\s*[=:]\s*["']?([^"'\s\n]+)["']?/i, "Access Token"},
      {~r/PRIVATE_KEY\s*[=:]\s*["']?([^"'\s\n]+)["']?/i, "Private Key"},

      # AWS Credentials
      {~r/AWS_ACCESS_KEY_ID\s*[=:]\s*["']?([^"'\s\n]+)["']?/i, "AWS Access Key"},
      {~r/AWS_SECRET_ACCESS_KEY\s*[=:]\s*["']?([^"'\s\n]+)["']?/i, "AWS Secret Key"},
      {~r/AWS_SESSION_TOKEN\s*[=:]\s*["']?([^"'\s\n]+)["']?/i, "AWS Session Token"},

      # Google/Firebase
      {~r/GOOGLE_APPLICATION_CREDENTIALS\s*[=:]\s*["']?([^"'\s\n]+)["']?/i,
       "Google Service Account"},
      {~r/FIREBASE_API_KEY\s*[=:]\s*["']?([^"'\s\n]+)["']?/i, "Firebase API Key"},

      # Social Media APIs
      {~r/TWITTER_API_KEY\s*[=:]\s*["']?([^"'\s\n]+)["']?/i, "Twitter API Key"},
      {~r/FACEBOOK_APP_SECRET\s*[=:]\s*["']?([^"'\s\n]+)["']?/i, "Facebook App Secret"},
      {~r/GITHUB_TOKEN\s*[=:]\s*["']?([^"'\s\n]+)["']?/i, "GitHub Token"},

      # Email and SMTP
      {~r/SMTP_PASSWORD\s*[=:]\s*["']?([^"'\s\n]+)["']?/i, "SMTP Password"},
      {~r/MAIL_PASSWORD\s*[=:]\s*["']?([^"'\s\n]+)["']?/i, "Mail Password"},

      # JWT and Encryption
      {~r/JWT_SECRET\s*[=:]\s*["']?([^"'\s\n]+)["']?/i, "JWT Secret"},
      {~r/ENCRYPTION_KEY\s*[=:]\s*["']?([^"'\s\n]+)["']?/i, "Encryption Key"},

      # Generic patterns
      {~r/password\s*[=:]\s*["']?([^"'\s\n]+)["']?/i, "Password"},
      {~r/token\s*[=:]\s*["']?([^"'\s\n]+)["']?/i, "Token"},
      {~r/key\s*[=:]\s*["']?([^"'\s\n]+)["']?/i, "Key"},

      # SSH Keys
      {~r/(-----BEGIN [A-Z ]+PRIVATE KEY-----[\s\S]*?-----END [A-Z ]+PRIVATE KEY-----)/i,
       "SSH Private Key"},
      {~r/(ssh-rsa [A-Za-z0-9+\/=]+)/i, "SSH Public Key"},

      # Certificates
      {~r/(-----BEGIN CERTIFICATE-----[\s\S]*?-----END CERTIFICATE-----)/i, "SSL Certificate"},

      # JWT Tokens
      {~r/(eyJ[A-Za-z0-9_-]+\.eyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+)/i, "JWT Token"},

      # Email addresses (could be usernames)
      {~r/([a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,})/i, "Email Address"},

      # URLs with credentials
      {~r/(https?:\/\/[^:]+:[^@]+@[^\/\s]+)/i, "URL with Credentials"}
    ]

    # Add file-type specific patterns
    patterns =
      case file_type do
        :wp_config -> base_patterns ++ wordpress_patterns()
        :php_config -> base_patterns ++ php_patterns()
        :django_settings -> base_patterns ++ django_patterns()
        _ -> base_patterns
      end

    extract_with_patterns(content, patterns)
  end

  defp wordpress_patterns do
    [
      {~r/define\s*\(\s*['"`]DB_PASSWORD['"`]\s*,\s*['"`]([^'"`]+)['"`]/i,
       "WordPress DB Password"},
      {~r/define\s*\(\s*['"`]DB_USER['"`]\s*,\s*['"`]([^'"`]+)['"`]/i, "WordPress DB User"},
      {~r/define\s*\(\s*['"`]DB_HOST['"`]\s*,\s*['"`]([^'"`]+)['"`]/i, "WordPress DB Host"},
      {~r/define\s*\(\s*['"`]AUTH_KEY['"`]\s*,\s*['"`]([^'"`]+)['"`]/i, "WordPress Auth Key"},
      {~r/define\s*\(\s*['"`]SECURE_AUTH_KEY['"`]\s*,\s*['"`]([^'"`]+)['"`]/i,
       "WordPress Secure Auth Key"},
      {~r/define\s*\(\s*['"`]LOGGED_IN_KEY['"`]\s*,\s*['"`]([^'"`]+)['"`]/i,
       "WordPress Logged In Key"},
      {~r/define\s*\(\s*['"`]NONCE_KEY['"`]\s*,\s*['"`]([^'"`]+)['"`]/i, "WordPress Nonce Key"}
    ]
  end

  defp php_patterns do
    [
      {~r/\$config\[['"`]database['"`]\]\[['"`]password['"`]\]\s*=\s*['"`]([^'"`]+)['"`]/i,
       "PHP Config DB Password"},
      {~r/\$config\[['"`]database['"`]\]\[['"`]username['"`]\]\s*=\s*['"`]([^'"`]+)['"`]/i,
       "PHP Config DB User"},
      {~r/\$_ENV\[['"`]([A-Z_]+)['"`]\]/i, "PHP Environment Variable"}
    ]
  end

  defp django_patterns do
    [
      {~r/SECRET_KEY\s*=\s*['"`]([^'"`]+)['"`]/i, "Django Secret Key"},
      {~r/DATABASE_PASSWORD\s*=\s*['"`]([^'"`]+)['"`]/i, "Django DB Password"},
      {~r/EMAIL_HOST_PASSWORD\s*=\s*['"`]([^'"`]+)['"`]/i, "Django Email Password"}
    ]
  end

  defp extract_with_patterns(content, patterns) do
    Enum.reduce(patterns, [], fn {regex, type}, acc ->
      case Regex.scan(regex, content, capture: :all_but_first) do
        [] ->
          acc

        matches ->
          extracted =
            Enum.map(matches, fn match ->
              value = if is_list(match), do: List.first(match), else: to_string(match)
              sanitized_value = String.slice(value, 0, 50) |> String.replace(~r/[\r\n]/, "")
              "#{type}: #{sanitized_value}#{if String.length(value) > 50, do: "...", else: ""}"
            end)

          extracted ++ acc
      end
    end)
    |> Enum.uniq()
  end

  defp perform_detailed_analysis(content, file_type, url) do
    analysis = %{
      file_size: byte_size(content),
      line_count: content |> String.split("\n") |> length(),
      contains_comments: String.contains?(content, "#") or String.contains?(content, "//"),
      contains_urls: Regex.match?(~r/https?:\/\//, content),
      contains_ip_addresses: Regex.match?(~r/\b(?:[0-9]{1,3}\.){3}[0-9]{1,3}\b/, content),
      encoding_issues: detect_encoding_issues(content),
      security_concerns: analyze_security_concerns(content, file_type)
    }

    # Add file-specific analysis
    case file_type do
      :env_file -> Map.put(analysis, :env_analysis, analyze_env_file(content))
      :wp_config -> Map.put(analysis, :wordpress_analysis, analyze_wordpress_config(content))
      :json_config -> Map.put(analysis, :json_analysis, analyze_json_config(content))
      _ -> analysis
    end
  end

  defp detect_encoding_issues(content) do
    %{
      has_null_bytes: String.contains?(content, <<0>>),
      has_high_ascii: Regex.match?(~r/[\x80-\xFF]/, content),
      looks_like_base64: Regex.match?(~r/^[A-Za-z0-9+\/]*={0,2}$/, String.trim(content))
    }
  end

  defp analyze_security_concerns(content, file_type) do
    concerns = []

    concerns =
      if String.contains?(String.downcase(content), "localhost"),
        do: ["Contains localhost references" | concerns],
        else: concerns

    concerns =
      if String.contains?(String.downcase(content), "127.0.0.1"),
        do: ["Contains loopback IP" | concerns],
        else: concerns

    concerns =
      if String.contains?(String.downcase(content), "admin"),
        do: ["Contains admin references" | concerns],
        else: concerns

    concerns =
      if String.contains?(String.downcase(content), "root"),
        do: ["Contains root user references" | concerns],
        else: concerns

    concerns =
      if Regex.match?(~r/password.*=.*['"`]?(?:password|123|admin|root|test)['"`]?/i, content),
        do: ["Contains weak passwords" | concerns],
        else: concerns

    concerns =
      if file_type in [:env_file, :config] and String.contains?(content, "DEBUG=true"),
        do: ["Debug mode enabled" | concerns],
        else: concerns

    concerns
  end

  defp analyze_env_file(content) do
    variables = Regex.scan(~r/^([A-Z_]+)\s*=\s*(.*)$/m, content, capture: :all_but_first)

    %{
      variable_count: length(variables),
      has_database_vars: Enum.any?(variables, fn [name, _] -> String.contains?(name, "DB_") end),
      has_api_keys: Enum.any?(variables, fn [name, _] -> String.contains?(name, "_KEY") end),
      has_secrets: Enum.any?(variables, fn [name, _] -> String.contains?(name, "SECRET") end),
      empty_values: Enum.count(variables, fn [_, value] -> String.trim(value) == "" end)
    }
  end

  defp analyze_wordpress_config(content) do
    defines = Regex.scan(~r/define\s*\(\s*['"`]([^'"`]+)['"`]/i, content, capture: :all_but_first)

    %{
      define_count: length(defines),
      has_db_config: Enum.any?(defines, fn [name] -> String.starts_with?(name, "DB_") end),
      has_auth_keys: Enum.any?(defines, fn [name] -> String.contains?(name, "_KEY") end),
      has_debug: String.contains?(content, "WP_DEBUG"),
      debug_enabled: String.contains?(content, "WP_DEBUG', true")
    }
  end

  defp analyze_json_config(content) do
    case Jason.decode(content) do
      {:ok, json} ->
        %{
          valid_json: true,
          key_count: count_json_keys(json),
          has_nested_objects: has_nested_objects?(json),
          contains_passwords: json_contains_passwords?(json)
        }

      {:error, _} ->
        %{
          valid_json: false,
          error: "Invalid JSON format"
        }
    end
  end

  defp count_json_keys(json) when is_map(json), do: map_size(json)
  defp count_json_keys(_), do: 0

  defp has_nested_objects?(json) when is_map(json) do
    Enum.any?(json, fn {_, value} -> is_map(value) end)
  end

  defp has_nested_objects?(_), do: false

  defp json_contains_passwords?(json) when is_map(json) do
    json
    |> Jason.encode!()
    |> String.downcase()
    |> then(&(String.contains?(&1, "password") or String.contains?(&1, "secret")))
  end

  defp json_contains_passwords?(_), do: false

  defp determine_risk_level(secrets) do
    secret_count = length(secrets)

    cond do
      secret_count == 0 -> :low
      secret_count <= 2 -> :medium
      secret_count <= 5 -> :high
      true -> :critical
    end
  end

  @spec get_common_credential_paths() :: list(String.t())
  def get_common_credential_paths do
    [
      "/.env",
      "/wp-config.php",
      "/wp-config.php.bak",
      "/wp-config.php.old",
      "/wp-config.php.save",
      "/wp-config.php.orig",
      "/wp-config.php~",
      "/config/database.yml",
      "/config/secrets.yml",
      "/settings.py",
      "/local_settings.py",
      "/config.php",
      "/configuration.php",
      "/app/config/parameters.yml",
      "/app/config/config.yml",
      "/.git/config",
      "/composer.json",
      "/package.json",
      "/web.config",
      "/.htaccess",
      "/database.ini",
      "/config.ini",
      "/settings.ini",
      "/config.json",
      "/appsettings.json",
      "/credentials.json",
      "/service-account.json"
    ]
  end
end
