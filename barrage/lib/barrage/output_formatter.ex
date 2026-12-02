defmodule Barrage.OutputFormatter do
  @moduledoc """
  Formats and displays scan results with detailed vulnerability information.
  """

  alias Barrage.{VulnerabilityExposer, VulnerabilityScanner, CredentialFetcher}

  @spec format_result(map(), map()) :: :ok
  def format_result(result, config) do
    unless config.quiet do
      case result do
        %{status_code: code, url: url, content_length: length} = full_result ->
          status_color = get_status_color(code)
          size_str = format_size(length)

          # Basic output
          base_output = "#{status_color}#{code}\e[0m      #{size_str}    #{url}"

          # Add intelligence if enabled
          enhanced_output =
            if config[:intelligent] do
              add_intelligence_info(base_output, full_result)
            else
              base_output
            end

          IO.puts(enhanced_output)

          # Print detailed vulnerability information if detailed_vulns flag and vulnerabilities found
          if Map.get(config, :detailed_vulns, false) do
            if Map.has_key?(full_result, :vulnerabilities) do
              print_vulnerability_details(full_result.vulnerabilities, config)
            end

            if Map.has_key?(full_result, :active_vulnerabilities) and
                 length(full_result.active_vulnerabilities) > 0 do
              print_active_vulnerability_details(full_result.active_vulnerabilities, config)
            end

            if Map.has_key?(full_result, :credential_data) and
                 not is_nil(full_result.credential_data) do
              print_credential_details(full_result.credential_data, config)
            end
          end

        %{status: :error, url: url, reason: reason} ->
          if config.verbose do
            IO.puts("\e[31mERROR\e[0m     -         #{url} (#{reason})")
          end

        _ ->
          :ok
      end
    end

    :ok
  end

  @spec print_summary(list(map()), map()) :: :ok
  def print_summary(results, config) do
    unless config.quiet do
      valid_results = Enum.reject(results, &is_nil/1)

      # Collect all vulnerabilities for summary
      all_vulnerabilities =
        valid_results
        |> Enum.flat_map(fn result -> Map.get(result, :vulnerabilities, []) end)
        |> Enum.reject(&is_nil/1)

      # Collect active vulnerabilities
      all_active_vulnerabilities =
        valid_results
        |> Enum.flat_map(fn result -> Map.get(result, :active_vulnerabilities, []) end)
        |> Enum.reject(&is_nil/1)

      # Collect credential data
      credential_findings =
        valid_results
        |> Enum.map(fn result -> Map.get(result, :credential_data) end)
        |> Enum.reject(&is_nil/1)

      IO.puts("")
      IO.puts("===============================================================")
      IO.puts("SCAN COMPLETE")
      IO.puts("===============================================================")
      IO.puts("Total requests: #{length(valid_results)}")

      # Group by status code
      by_status =
        Enum.group_by(valid_results, fn result ->
          Map.get(result, :status_code, :error)
        end)

      Enum.each(by_status, fn {status, items} ->
        IO.puts("Status #{status}: #{length(items)} responses")
      end)

      # Print vulnerability summary
      if length(all_vulnerabilities) > 0 do
        print_vulnerability_summary(all_vulnerabilities)
      end

      # Print active vulnerability summary
      if length(all_active_vulnerabilities) > 0 do
        print_active_vulnerability_summary(all_active_vulnerabilities)
      end

      # Print credential findings summary
      if length(credential_findings) > 0 do
        print_credential_summary(credential_findings)
      end

      IO.puts("===============================================================")
      print_legal_footer()
    end

    :ok
  end

  defp print_legal_footer do
    IO.puts("")
    IO.puts("⚖️  LEGAL DISCLAIMER:")
    IO.puts("Results above are for authorized security testing only.")
    IO.puts("Unauthorized use of this information may violate laws.")
    IO.puts("Users are solely responsible for legal compliance.")
    IO.puts("")
    IO.puts("📄 License: See LICENSE file for usage restrictions")
    IO.puts("🔒 Report security issues responsibly")
    IO.puts("===============================================================")
  end

  def get_status_color(code) do
    case code do
      # Green
      200 -> "\e[32m"
      # Green
      201 -> "\e[32m"
      # Green
      204 -> "\e[32m"
      # Yellow
      301 -> "\e[33m"
      # Yellow
      302 -> "\e[33m"
      # Yellow
      307 -> "\e[33m"
      # Magenta
      401 -> "\e[35m"
      # Magenta
      403 -> "\e[35m"
      # Red
      500 -> "\e[31m"
      # White
      _ -> "\e[37m"
    end
  end

  def format_size(bytes) when is_integer(bytes) do
    cond do
      bytes >= 1024 * 1024 ->
        "#{Float.round(bytes / (1024 * 1024), 2)}MB"

      bytes >= 1024 ->
        "#{Float.round(bytes / 1024, 2)}KB"

      true ->
        "#{bytes}B"
    end
    |> String.pad_leading(8)
  end

  def format_size(_), do: "     -  "

  defp add_intelligence_info(base_output, result) do
    info_parts = []

    # Add file type info
    info_parts =
      if Map.get(result, :file_type) != :unknown do
        [format_file_type(result.file_type) | info_parts]
      else
        info_parts
      end

    # Add technology info
    info_parts =
      if length(Map.get(result, :technologies, [])) > 0 do
        tech_str =
          result.technologies
          |> Enum.map(&format_technology/1)
          |> Enum.join(", ")

        ["\e[36m[#{tech_str}]\e[0m" | info_parts]
      else
        info_parts
      end

    # Add security findings
    info_parts =
      if length(Map.get(result, :security_findings, [])) > 0 do
        findings_str =
          result.security_findings
          # Remove duplicates
          |> Enum.uniq()
          # Limit to first 3 findings
          |> Enum.take(3)
          |> Enum.map(&format_security_finding/1)
          |> Enum.join(", ")

        ["\e[31m⚠ #{findings_str}\e[0m" | info_parts]
      else
        info_parts
      end

    case info_parts do
      [] -> base_output
      parts -> base_output <> "  " <> Enum.join(Enum.reverse(parts), " ")
    end
  end

  defp format_file_type(file_type) do
    type_str =
      case file_type do
        :php -> "PHP"
        :javascript -> "JS"
        :css -> "CSS"
        :json -> "JSON"
        :xml -> "XML"
        :html -> "HTML"
        :text -> "TXT"
        :pdf -> "PDF"
        :archive -> "ZIP"
        :database -> "DB"
        :log -> "LOG"
        :backup -> "BAK"
        :config -> "CFG"
        _ -> ""
      end

    if type_str != "" do
      "\e[33m[#{type_str}]\e[0m"
    else
      ""
    end
  end

  defp format_technology(tech) do
    case tech do
      :elixir_phoenix -> "Phoenix"
      :vue_nuxt -> "Vue"
      :react_next -> "React"
      :php_laravel -> "Laravel"
      :wordpress -> "WordPress"
      :django_python -> "Django"
      :nodejs_express -> "Node.js"
      _ -> Atom.to_string(tech)
    end
  end

  defp format_security_finding(finding) do
    case finding do
      :sql_error_disclosure -> "SQL Error"
      :php_error_disclosure -> "PHP Error"
      :python_error_disclosure -> "Python Error"
      :exception_disclosure -> "Exception"
      :debug_info_disclosure -> "Debug Info"
      :stacktrace_disclosure -> "Stacktrace"
      :localhost_reference -> "Localhost"
      :password_reference -> "Password"
      :secret_reference -> "Secret"
      :api_key_reference -> "API Key"
      :token_reference -> "Token"
      :git_exposure -> "Git Exposed"
      :svn_exposure -> "SVN Exposed"
      :env_file_exposure -> "ENV File"
      :backup_file_exposure -> "Backup File"
      :temp_file_exposure -> "Temp File"
      :config_file_exposure -> "Config File"
      :missing_security_headers -> "Missing Headers"
      :directory_listing -> "Dir Listing"
      _ -> Atom.to_string(finding)
    end
  end

  defp print_vulnerability_details(vulnerabilities, _config) do
    Enum.each(vulnerabilities, fn vuln ->
      severity_color = VulnerabilityExposer.get_severity_color(vuln.severity)
      severity_symbol = VulnerabilityExposer.get_severity_symbol(vuln.severity)

      IO.puts("")

      IO.puts(
        "#{severity_color}┌─ #{severity_symbol} #{String.upcase(Atom.to_string(vuln.severity))} - #{vuln.title}\e[0m"
      )

      IO.puts("#{severity_color}│ URL: #{vuln.url}\e[0m")
      IO.puts("#{severity_color}│ CVSS: #{vuln.cvss_score}/10.0\e[0m")
      IO.puts("#{severity_color}│ Description: #{vuln.description}\e[0m")

      if not Enum.empty?(vuln.evidence) do
        IO.puts("#{severity_color}│ Evidence:\e[0m")

        Enum.each(vuln.evidence, fn evidence ->
          IO.puts("#{severity_color}│   • #{evidence}\e[0m")
        end)
      end

      if String.length(vuln.extracted_content) > 0 do
        IO.puts("#{severity_color}│ Extracted Content:\e[0m")

        vuln.extracted_content
        |> String.split("\n")
        # Limit to first 5 lines
        |> Enum.take(5)
        |> Enum.each(fn line ->
          IO.puts("#{severity_color}│   #{line}\e[0m")
        end)
      end

      IO.puts("#{severity_color}└─ Remediation:\e[0m")

      vuln.remediation
      |> String.split("\n")
      # Limit to first 3 lines
      |> Enum.take(3)
      |> Enum.each(fn line ->
        if String.trim(line) != "" do
          IO.puts("    #{line}")
        end
      end)
    end)
  end

  defp print_vulnerability_summary(vulnerabilities) do
    IO.puts("")
    IO.puts("🔍 SECURITY FINDINGS SUMMARY")
    IO.puts("===============================================================")

    # Group by severity
    by_severity = Enum.group_by(vulnerabilities, & &1.severity)

    severity_order = [:critical, :high, :medium, :low, :info]

    Enum.each(severity_order, fn severity ->
      vulns = Map.get(by_severity, severity, [])

      if length(vulns) > 0 do
        severity_color = VulnerabilityExposer.get_severity_color(severity)
        severity_symbol = VulnerabilityExposer.get_severity_symbol(severity)

        IO.puts(
          "#{severity_color}#{severity_symbol} #{String.upcase(Atom.to_string(severity))}: #{length(vulns)} findings\e[0m"
        )

        # Show unique vulnerability types
        unique_types = vulns |> Enum.map(& &1.type) |> Enum.uniq()

        Enum.each(unique_types, fn type ->
          count = Enum.count(vulns, &(&1.type == type))
          type_name = format_vulnerability_type(type)
          IO.puts("#{severity_color}  • #{type_name}: #{count} instance(s)\e[0m")
        end)
      end
    end)

    # Show most critical findings
    critical_and_high =
      vulnerabilities
      |> Enum.filter(&(&1.severity in [:critical, :high]))
      |> Enum.sort_by(& &1.cvss_score, &>=/2)
      |> Enum.take(3)

    if length(critical_and_high) > 0 do
      IO.puts("")
      IO.puts("🚨 TOP CRITICAL FINDINGS:")

      Enum.each(critical_and_high, fn vuln ->
        severity_color = VulnerabilityExposer.get_severity_color(vuln.severity)
        IO.puts("#{severity_color}• #{vuln.title} (CVSS: #{vuln.cvss_score}) - #{vuln.url}\e[0m")
      end)
    end

    print_exposed_credentials(vulnerabilities)
  end

  # Show the ACTUAL exposed secrets, grouped by the URL that leaked them, so the
  # site owner can see exactly what to rotate/close — not just a count.
  defp print_exposed_credentials(vulnerabilities) do
    credential_findings =
      Enum.filter(vulnerabilities, &(&1.type == :credential_exposure))

    if credential_findings != [] do
      IO.puts("")
      IO.puts("\e[31m🔑 EXPOSED CREDENTIALS — rotate/secure these immediately:\e[0m")
      IO.puts("===============================================================")

      credential_findings
      |> Enum.group_by(& &1.url)
      |> Enum.each(fn {url, findings} ->
        secrets =
          findings
          |> Enum.flat_map(&Map.get(&1, :evidence, []))
          |> Enum.uniq()

        IO.puts("\e[33m• #{url}\e[0m")

        secrets
        |> Enum.take(20)
        |> Enum.each(fn secret -> IO.puts("    \e[31m#{secret}\e[0m") end)

        if length(secrets) > 20 do
          IO.puts("    … and #{length(secrets) - 20} more")
        end
      end)

      IO.puts("")
      IO.puts("   → These values are visible to anyone who can reach the URL.")
      IO.puts("   → Rotate every exposed secret and block public access to the file.")
    end
  end

  defp format_vulnerability_type(type) do
    case type do
      :missing_security_headers ->
        "Missing Security Headers"

      :credential_exposure ->
        "Credential Exposure"

      :database_exposure ->
        "Database Information Disclosure"

      :configuration_exposure ->
        "Configuration File Exposure"

      :error_disclosure ->
        "Error Information Disclosure"

      :directory_listing ->
        "Directory Listing"

      :backup_file_exposure ->
        "Backup File Exposure"

      :version_disclosure ->
        "Version Information Disclosure"

      :debug_information ->
        "Debug Information"

      :session_security ->
        "Session Security Issues"

      _ ->
        type
        |> Atom.to_string()
        |> String.replace("_", " ")
        |> String.split(" ")
        |> Enum.map(&String.capitalize/1)
        |> Enum.join(" ")
    end
  end

  defp print_active_vulnerability_details(vulnerabilities, _config) do
    IO.puts("")
    IO.puts("\e[31m🎯 ACTIVE VULNERABILITY SCAN RESULTS:\e[0m")

    Enum.each(vulnerabilities, fn vuln ->
      severity_color = get_vuln_severity_color(vuln.severity)

      IO.puts("")

      IO.puts(
        "#{severity_color}┌─ 🔴 #{String.upcase(Atom.to_string(vuln.severity))} - #{vuln.description}\e[0m"
      )

      IO.puts("#{severity_color}│ Type: #{format_active_vuln_type(vuln.type)}\e[0m")
      IO.puts("#{severity_color}│ URL: #{vuln.url}\e[0m")
      IO.puts("#{severity_color}│ Method: #{vuln.method}\e[0m")
      IO.puts("#{severity_color}│ CVSS: #{vuln.cvss_score}/10.0\e[0m")
      IO.puts("#{severity_color}│ Confidence: #{vuln.confidence}\e[0m")

      if String.length(vuln.payload) > 0 do
        IO.puts(
          "#{severity_color}│ Payload: #{String.slice(vuln.payload, 0, 100)}#{if String.length(vuln.payload) > 100, do: "...", else: ""}\e[0m"
        )
      end

      if String.length(vuln.evidence) > 0 do
        IO.puts("#{severity_color}│ Evidence:\e[0m")

        vuln.evidence
        |> String.split("\n")
        |> Enum.take(3)
        |> Enum.each(fn line ->
          if String.trim(line) != "" do
            IO.puts(
              "#{severity_color}│   #{String.slice(line, 0, 80)}#{if String.length(line) > 80, do: "...", else: ""}\e[0m"
            )
          end
        end)
      end

      IO.puts("#{severity_color}└─ Remediation: #{vuln.remediation}\e[0m")
    end)
  end

  defp print_credential_details(credential_data, _config) do
    IO.puts("")
    IO.puts("\e[33m🔑 CREDENTIAL ANALYSIS RESULTS:\e[0m")

    risk_color = get_risk_color(credential_data.risk_level)

    IO.puts("")
    IO.puts("#{risk_color}┌─ 🔐 EXPOSED CREDENTIALS DETECTED\e[0m")
    IO.puts("#{risk_color}│ File: #{credential_data.file_path}\e[0m")
    IO.puts("#{risk_color}│ Type: #{format_file_type_name(credential_data.file_type)}\e[0m")

    IO.puts(
      "#{risk_color}│ Risk Level: #{String.upcase(Atom.to_string(credential_data.risk_level))}\e[0m"
    )

    IO.puts("#{risk_color}│ Secrets Found: #{length(credential_data.extracted_secrets)}\e[0m")

    if length(credential_data.extracted_secrets) > 0 do
      IO.puts("#{risk_color}│ Extracted Secrets:\e[0m")

      credential_data.extracted_secrets
      # Limit to first 10
      |> Enum.take(10)
      |> Enum.each(fn secret ->
        IO.puts("#{risk_color}│   • #{secret}\e[0m")
      end)

      if length(credential_data.extracted_secrets) > 10 do
        IO.puts(
          "#{risk_color}│   ... and #{length(credential_data.extracted_secrets) - 10} more\e[0m"
        )
      end
    end

    IO.puts("#{risk_color}│ File Analysis:\e[0m")
    IO.puts("#{risk_color}│   Size: #{credential_data.analysis.file_size} bytes\e[0m")
    IO.puts("#{risk_color}│   Lines: #{credential_data.analysis.line_count}\e[0m")

    if length(credential_data.analysis.security_concerns) > 0 do
      IO.puts("#{risk_color}│ Security Concerns:\e[0m")

      Enum.each(credential_data.analysis.security_concerns, fn concern ->
        IO.puts("#{risk_color}│   ⚠️  #{concern}\e[0m")
      end)
    end

    IO.puts(
      "#{risk_color}└─ Recommendation: Immediately secure or remove this file from web access\e[0m"
    )
  end

  defp print_active_vulnerability_summary(vulnerabilities) do
    IO.puts("")
    IO.puts("🎯 ACTIVE VULNERABILITY SUMMARY")
    IO.puts("===============================================================")

    # Group by type
    by_type = Enum.group_by(vulnerabilities, & &1.type)
    # Group by severity
    by_severity = Enum.group_by(vulnerabilities, & &1.severity)

    IO.puts("📊 Vulnerability Types Found:")

    Enum.each(by_type, fn {type, vulns} ->
      type_name = format_active_vuln_type(type)
      IO.puts("  • #{type_name}: #{length(vulns)} instance(s)")
    end)

    IO.puts("")
    IO.puts("🚨 Severity Breakdown:")
    severity_order = [:critical, :high, :medium, :low]

    Enum.each(severity_order, fn severity ->
      vulns = Map.get(by_severity, severity, [])

      if length(vulns) > 0 do
        severity_color = get_vuln_severity_color(severity)

        IO.puts(
          "#{severity_color}  #{String.upcase(Atom.to_string(severity))}: #{length(vulns)} vulnerabilities\e[0m"
        )
      end
    end)

    # Show highest CVSS scores
    top_vulnerabilities =
      vulnerabilities
      |> Enum.sort_by(& &1.cvss_score, &>=/2)
      |> Enum.take(3)

    if length(top_vulnerabilities) > 0 do
      IO.puts("")
      IO.puts("🔴 Highest Risk Vulnerabilities:")

      Enum.each(top_vulnerabilities, fn vuln ->
        severity_color = get_vuln_severity_color(vuln.severity)

        IO.puts(
          "#{severity_color}  • #{format_active_vuln_type(vuln.type)} (CVSS: #{vuln.cvss_score}) - #{vuln.url}\e[0m"
        )
      end)
    end
  end

  defp print_credential_summary(credential_findings) do
    IO.puts("")
    IO.puts("🔑 CREDENTIAL EXPOSURE SUMMARY")
    IO.puts("===============================================================")

    total_secrets =
      credential_findings
      |> Enum.map(&length(&1.extracted_secrets))
      |> Enum.sum()

    IO.puts("📁 Files Analyzed: #{length(credential_findings)}")
    IO.puts("🔐 Total Secrets Found: #{total_secrets}")

    # Group by risk level
    by_risk = Enum.group_by(credential_findings, & &1.risk_level)
    risk_order = [:critical, :high, :medium, :low]

    IO.puts("")
    IO.puts("⚠️  Risk Level Breakdown:")

    Enum.each(risk_order, fn risk ->
      files = Map.get(by_risk, risk, [])

      if length(files) > 0 do
        risk_color = get_risk_color(risk)

        IO.puts(
          "#{risk_color}  #{String.upcase(Atom.to_string(risk))}: #{length(files)} file(s)\e[0m"
        )
      end
    end)

    # Show file types
    by_type = Enum.group_by(credential_findings, & &1.file_type)
    IO.puts("")
    IO.puts("📋 File Types:")

    Enum.each(by_type, fn {type, files} ->
      IO.puts("  • #{format_file_type_name(type)}: #{length(files)} file(s)")
    end)

    # Show most critical files
    critical_files =
      credential_findings
      |> Enum.filter(&(&1.risk_level in [:critical, :high]))
      |> Enum.sort_by(&length(&1.extracted_secrets), &>=/2)
      |> Enum.take(3)

    if length(critical_files) > 0 do
      IO.puts("")
      IO.puts("🚨 Most Critical Files:")

      Enum.each(critical_files, fn file ->
        risk_color = get_risk_color(file.risk_level)

        IO.puts(
          "#{risk_color}  • #{file.file_path} (#{length(file.extracted_secrets)} secrets)\e[0m"
        )
      end)
    end
  end

  # Helper functions for the new display methods
  defp get_vuln_severity_color(severity) do
    case severity do
      # Bright red
      :critical -> "\e[31;1m"
      # Red
      :high -> "\e[31m"
      # Yellow
      :medium -> "\e[33m"
      # Cyan
      :low -> "\e[36m"
      # White
      _ -> "\e[37m"
    end
  end

  defp get_risk_color(risk_level) do
    case risk_level do
      # Bright red
      :critical -> "\e[31;1m"
      # Red
      :high -> "\e[31m"
      # Yellow
      :medium -> "\e[33m"
      # Cyan
      :low -> "\e[36m"
      # White
      _ -> "\e[37m"
    end
  end

  defp format_active_vuln_type(type) do
    case type do
      :sql_injection ->
        "SQL Injection"

      :xss ->
        "Cross-Site Scripting (XSS)"

      :file_inclusion ->
        "File Inclusion"

      :command_injection ->
        "Command Injection"

      :directory_traversal ->
        "Directory Traversal"

      :csrf ->
        "Cross-Site Request Forgery (CSRF)"

      :session_security ->
        "Session Security Issue"

      _ ->
        type
        |> Atom.to_string()
        |> String.replace("_", " ")
        |> String.split(" ")
        |> Enum.map(&String.capitalize/1)
        |> Enum.join(" ")
    end
  end

  defp format_file_type_name(file_type) do
    case file_type do
      :env_file ->
        "Environment File (.env)"

      :wp_config ->
        "WordPress Configuration"

      :php_config ->
        "PHP Configuration"

      :database_config ->
        "Database Configuration"

      :django_settings ->
        "Django Settings"

      :json_config ->
        "JSON Configuration"

      :yaml_config ->
        "YAML Configuration"

      :ini_file ->
        "INI Configuration"

      :web_config ->
        "Web.config"

      :htaccess ->
        ".htaccess"

      :git_config ->
        "Git Configuration"

      :composer_config ->
        "Composer Configuration"

      :package_config ->
        "Package Configuration"

      _ ->
        file_type
        |> Atom.to_string()
        |> String.replace("_", " ")
        |> String.split(" ")
        |> Enum.map(&String.capitalize/1)
        |> Enum.join(" ")
    end
  end
end
