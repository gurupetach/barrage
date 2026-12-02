defmodule Barrage.OutputFormatterCoverageTest do
  use ExUnit.Case
  import ExUnit.CaptureIO

  describe "comprehensive coverage tests" do
    test "format_result with detailed vulnerabilities" do
      result = %{
        status_code: 200,
        url: "http://example.com/test",
        content_length: 1024,
        file_type: :php,
        technologies: [:php_laravel],
        security_findings: [:missing_security_headers],
        vulnerabilities: [
          %{
            type: :missing_security_headers,
            severity: :medium,
            title: "Missing Security Headers",
            url: "http://example.com/test",
            cvss_score: 5.3,
            description: "Security headers missing",
            evidence: ["CSP", "HSTS"],
            extracted_content: "Sample content",
            remediation: "Add security headers"
          }
        ],
        active_vulnerabilities: [
          %{
            type: :sql_injection,
            severity: :high,
            url: "http://example.com/test",
            method: "GET",
            payload: "' OR 1=1--",
            evidence: "SQL error found",
            confidence: :high,
            description: "SQL injection found",
            remediation: "Use parameterized queries",
            cvss_score: 8.1
          }
        ],
        credential_data: %{
          file_path: "http://example.com/.env",
          file_type: :env_file,
          risk_level: :high,
          extracted_secrets: ["API_KEY: secret123"],
          analysis: %{
            file_size: 256,
            line_count: 5,
            security_concerns: ["Contains weak passwords"]
          }
        }
      }

      config = %{quiet: false, detailed_vulns: true}

      output =
        capture_io(fn ->
          Barrage.OutputFormatter.format_result(result, config)
        end)

      assert String.contains?(output, "http://example.com/test")
      assert String.contains?(output, "200")
    end

    test "print_summary with vulnerabilities" do
      results = [
        %{
          status_code: 200,
          url: "http://example.com/test1",
          vulnerabilities: [
            %{type: :missing_security_headers, severity: :medium, cvss_score: 5.3}
          ],
          active_vulnerabilities: [
            %{
              type: :sql_injection,
              severity: :high,
              cvss_score: 8.1,
              url: "http://example.com/test1"
            }
          ],
          credential_data: %{
            file_path: "http://example.com/.env",
            file_type: :env_file,
            risk_level: :high,
            extracted_secrets: ["API_KEY: secret"]
          }
        },
        %{
          status_code: 404,
          url: "http://example.com/test2",
          vulnerabilities: [],
          active_vulnerabilities: [],
          credential_data: nil
        }
      ]

      config = %{quiet: false}

      output =
        capture_io(fn ->
          Barrage.OutputFormatter.print_summary(results, config)
        end)

      assert String.contains?(output, "SCAN COMPLETE")
      assert String.contains?(output, "Total requests: 2")
      assert String.contains?(output, "Status 200: 1")
      assert String.contains?(output, "Status 404: 1")
    end

    test "get_status_color for different codes" do
      assert Barrage.OutputFormatter.get_status_color(200) == "\e[32m"
      assert Barrage.OutputFormatter.get_status_color(301) == "\e[33m"
      # Fix expected color
      assert Barrage.OutputFormatter.get_status_color(403) == "\e[35m"
      assert Barrage.OutputFormatter.get_status_color(500) == "\e[31m"
      assert Barrage.OutputFormatter.get_status_color(999) == "\e[37m"
    end

    test "format_size for different sizes" do
      assert String.contains?(Barrage.OutputFormatter.format_size(0), "0B")
      # Fix expected format
      assert String.contains?(Barrage.OutputFormatter.format_size(1024), "1.0KB")
      # Fix expected format
      assert String.contains?(Barrage.OutputFormatter.format_size(1_048_576), "1.0MB")
    end

    test "formats error response" do
      result = %{status: :error, url: "http://example.com/error", reason: "timeout"}
      config = %{quiet: false, verbose: true}

      output =
        capture_io(fn ->
          Barrage.OutputFormatter.format_result(result, config)
        end)

      assert String.contains?(output, "ERROR")
      assert String.contains?(output, "timeout")
    end

    test "handles quiet mode" do
      result = %{
        status_code: 200,
        url: "http://example.com/test",
        content_length: 1024
      }

      config = %{quiet: true}

      output =
        capture_io(fn ->
          Barrage.OutputFormatter.format_result(result, config)
        end)

      assert output == ""
    end
  end
end
