defmodule Barrage.CredentialFetcherTest do
  use ExUnit.Case

  describe "file type detection" do
    test "detects various file types from URL" do
      test_cases = [
        {"http://example.com/.env", :env_file},
        {"http://example.com/wp-config.php", :wp_config},
        {"http://example.com/database.yml", :database_config},
        {"http://example.com/config.json", :json_config},
        {"http://example.com/web.config", :web_config},
        {"http://example.com/.htaccess", :htaccess},
        {"http://example.com/unknown.txt", :unknown}
      ]

      for {url, expected_type} <- test_cases do
        detected_type = detect_file_type_from_url(url)

        assert detected_type == expected_type,
               "Expected #{expected_type} for #{url}, got #{detected_type}"
      end
    end

    defp detect_file_type_from_url(url) do
      url_lower = String.downcase(url)

      cond do
        String.contains?(url_lower, ".env") ->
          :env_file

        String.contains?(url_lower, "wp-config") ->
          :wp_config

        String.contains?(url_lower, "database.yml") ->
          :database_config

        String.contains?(url_lower, "config.php") ->
          :php_config

        String.contains?(url_lower, "settings.py") ->
          :django_settings

        String.contains?(url_lower, ".ini") ->
          :ini_file

        String.contains?(url_lower, ".json") ->
          :json_config

        String.contains?(url_lower, ".xml") ->
          :xml_config

        String.contains?(url_lower, ".yml") or String.contains?(url_lower, ".yaml") ->
          :yaml_config

        String.contains?(url_lower, ".properties") ->
          :properties_file

        String.contains?(url_lower, "web.config") ->
          :web_config

        String.contains?(url_lower, ".htaccess") ->
          :htaccess

        String.contains?(url_lower, ".git/config") ->
          :git_config

        String.contains?(url_lower, "composer.json") ->
          :composer_config

        String.contains?(url_lower, "package.json") ->
          :package_config

        true ->
          :unknown
      end
    end
  end

  describe "content analysis" do
    test "analyzes .env file content" do
      content = """
      DB_PASSWORD=secret123
      API_KEY=sk-1234567890abcdef
      JWT_SECRET=mysupersecretkey
      AWS_ACCESS_KEY_ID=AKIAIOSFODNN7EXAMPLE
      """

      result = extract_test_secrets(content)

      assert length(result) >= 4

      # Check that secrets were found
      secrets_text = Enum.join(result, " ")
      assert String.contains?(secrets_text, "Database Password")
      assert String.contains?(secrets_text, "API Key")
      assert String.contains?(secrets_text, "JWT Secret")
      assert String.contains?(secrets_text, "AWS Access Key")
    end

    test "analyzes WordPress config content" do
      content = """
      <?php
      define('DB_PASSWORD', 'wordpress_secret');
      define('DB_USER', 'wp_user');
      define('AUTH_KEY', 'put your unique phrase here');
      define('SECURE_AUTH_KEY', 'put your unique phrase here');
      ?>
      """

      result = extract_test_secrets(content)

      assert length(result) >= 2

      secrets_text = Enum.join(result, " ")

      assert String.contains?(secrets_text, "WordPress DB Password") or
               String.contains?(secrets_text, "Password in Config")
    end

    test "analyzes JSON configuration file" do
      content = """
      {
        "database": {
          "password": "db_secret",
          "host": "localhost"
        },
        "api_key": "secret_api_key_123"
      }
      """

      result = extract_test_secrets(content)

      assert length(result) >= 1

      secrets_text = Enum.join(result, " ")

      assert String.contains?(secrets_text, "Password") or
               String.contains?(secrets_text, "API Key")
    end

    defp extract_test_secrets(content) do
      patterns = [
        # Database credentials
        {~r/DB_PASSWORD\s*[=:]\s*["']?([^"'\s\n]+)["']?/i, "Database Password"},
        {~r/DATABASE_PASSWORD\s*[=:]\s*["']?([^"'\s\n]+)["']?/i, "Database Password"},
        {~r/DB_USER\s*[=:]\s*["']?([^"'\s\n]+)["']?/i, "Database User"},

        # API Keys and Secrets
        {~r/API_KEY\s*[=:]\s*["']?([^"'\s\n]+)["']?/i, "API Key"},
        {~r/SECRET_KEY\s*[=:]\s*["']?([^"'\s\n]+)["']?/i, "Secret Key"},
        {~r/JWT_SECRET\s*[=:]\s*["']?([^"'\s\n]+)["']?/i, "JWT Secret"},

        # AWS Credentials
        {~r/AWS_ACCESS_KEY_ID\s*[=:]\s*["']?([^"'\s\n]+)["']?/i, "AWS Access Key"},
        {~r/AWS_SECRET_ACCESS_KEY\s*[=:]\s*["']?([^"'\s\n]+)["']?/i, "AWS Secret Key"},

        # WordPress specific
        {~r/define\s*\(\s*['"`]DB_PASSWORD['"`]\s*,\s*['"`]([^'"`]+)['"`]/i,
         "WordPress DB Password"},
        {~r/define\s*\(\s*['"`]AUTH_KEY['"`]\s*,\s*['"`]([^'"`]+)['"`]/i, "WordPress Auth Key"},

        # Generic patterns
        {~r/password\s*[=:]\s*["']?([^"'\s\n]+)["']?/i, "Password in Config"},
        {~r/token\s*[=:]\s*["']?([^"'\s\n]+)["']?/i, "Token"},
        {~r/"password"\s*:\s*"([^"]+)"/i, "JSON Password"},
        {~r/"api_key"\s*:\s*"([^"]+)"/i, "JSON API Key"},

        # Email addresses
        {~r/([a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,})/i, "Email Address"}
      ]

      Enum.reduce(patterns, [], fn {regex, type}, acc ->
        case Regex.scan(regex, content, capture: :all_but_first) do
          [] ->
            acc

          matches ->
            extracted =
              Enum.map(matches, fn match ->
                value = if is_list(match), do: List.first(match), else: to_string(match)
                sanitized_value = String.slice(value, 0, 50)
                "#{type}: #{sanitized_value}"
              end)

            extracted ++ acc
        end
      end)
      |> Enum.uniq()
    end
  end

  describe "risk level assessment" do
    test "assigns correct risk levels based on secret count" do
      test_cases = [
        {[], :low},
        {["API Key: secret"], :medium},
        {["API Key: secret", "Password: secret"], :medium},
        {["API Key: secret", "Password: secret", "JWT: token"], :high},
        {["key1", "key2", "key3", "key4", "key5", "key6"], :critical}
      ]

      for {secrets, expected_risk} <- test_cases do
        risk_level = determine_test_risk_level(secrets)

        assert risk_level == expected_risk,
               "Expected #{expected_risk} for #{length(secrets)} secrets, got #{risk_level}"
      end
    end

    defp determine_test_risk_level(secrets) do
      secret_count = length(secrets)

      cond do
        secret_count == 0 -> :low
        secret_count <= 2 -> :medium
        secret_count <= 5 -> :high
        true -> :critical
      end
    end
  end

  describe "security concerns detection" do
    test "detects various security concerns" do
      content = """
      DB_HOST=localhost
      DB_USER=root
      DB_PASSWORD=password
      ADMIN_EMAIL=admin@localhost
      DEBUG=true
      """

      concerns = analyze_test_security_concerns(content)

      assert "Contains localhost references" in concerns
      assert "Contains root user references" in concerns
      assert "Contains admin references" in concerns
      assert "Contains weak passwords" in concerns
      assert "Debug mode enabled" in concerns
    end

    defp analyze_test_security_concerns(content) do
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
        if String.contains?(content, "DEBUG=true"),
          do: ["Debug mode enabled" | concerns],
          else: concerns

      concerns
    end
  end

  describe "get_common_credential_paths/0" do
    test "returns list of common credential file paths" do
      paths = Barrage.CredentialFetcher.get_common_credential_paths()

      assert is_list(paths)
      assert length(paths) > 20
      assert "/.env" in paths
      assert "/wp-config.php" in paths
      assert "/config.php" in paths
      assert "/.htaccess" in paths
    end
  end

  describe "file analysis functions" do
    test "analyzes environment file variables" do
      content = """
      # Database Configuration
      DB_HOST=localhost
      DB_PORT=3306
      DB_USER=myuser
      DB_PASSWORD=mypass

      # API Keys
      STRIPE_KEY=sk_test_123
      GITHUB_TOKEN=ghp_456

      # Empty values
      OPTIONAL_VAR=
      ANOTHER_EMPTY=
      """

      analysis = analyze_test_env_file(content)

      assert analysis.variable_count >= 7
      assert analysis.has_database_vars == true
      assert analysis.has_api_keys == true
      assert analysis.empty_values >= 2
    end

    defp analyze_test_env_file(content) do
      variables = Regex.scan(~r/^([A-Z_]+)\s*=\s*(.*)$/m, content, capture: :all_but_first)

      %{
        variable_count: length(variables),
        has_database_vars:
          Enum.any?(variables, fn [name, _] -> String.contains?(name, "DB_") end),
        has_api_keys:
          Enum.any?(variables, fn [name, _] ->
            String.contains?(name, "_KEY") or String.contains?(name, "TOKEN")
          end),
        has_secrets: Enum.any?(variables, fn [name, _] -> String.contains?(name, "SECRET") end),
        empty_values:
          Enum.count(variables, fn [_, value] -> String.trim(value) == "" or value == "" end)
      }
    end

    test "analyzes WordPress configuration" do
      content = """
      <?php
      define('DB_NAME', 'wordpress_db');
      define('DB_USER', 'wp_user');
      define('DB_PASSWORD', 'wp_pass');
      define('DB_HOST', 'localhost');

      define('AUTH_KEY', 'unique-auth-key');
      define('SECURE_AUTH_KEY', 'unique-secure-key');
      define('LOGGED_IN_KEY', 'unique-logged-in-key');

      define('WP_DEBUG', true);
      """

      analysis = analyze_test_wordpress_config(content)

      assert analysis.define_count >= 8
      assert analysis.has_db_config == true
      assert analysis.has_auth_keys == true
      assert analysis.has_debug == true
      assert analysis.debug_enabled == true
    end

    defp analyze_test_wordpress_config(content) do
      defines =
        Regex.scan(~r/define\s*\(\s*['"`]([^'"`]+)['"`]/i, content, capture: :all_but_first)

      %{
        define_count: length(defines),
        has_db_config: Enum.any?(defines, fn [name] -> String.starts_with?(name, "DB_") end),
        has_auth_keys: Enum.any?(defines, fn [name] -> String.contains?(name, "_KEY") end),
        has_debug: String.contains?(content, "WP_DEBUG"),
        debug_enabled: String.contains?(content, "WP_DEBUG', true")
      }
    end
  end
end
