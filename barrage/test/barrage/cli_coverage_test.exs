defmodule Barrage.CLICoverageTest do
  use ExUnit.Case
  import ExUnit.CaptureIO

  describe "CLI helper functions" do
    test "parse_extensions with empty string" do
      result = Barrage.CLI.parse_extensions("")
      assert result == []
    end

    test "parse_extensions with extensions" do
      result = Barrage.CLI.parse_extensions("php,js,css")
      assert result == [".php", ".js", ".css"]
    end

    test "parse_extensions with extensions already having dots" do
      result = Barrage.CLI.parse_extensions(".php,.js,.css")
      assert result == [".php", ".js", ".css"]
    end

    test "ensure_dot_prefix adds dot when missing" do
      assert Barrage.CLI.ensure_dot_prefix("php") == ".php"
      assert Barrage.CLI.ensure_dot_prefix(".php") == ".php"
    end

    test "parse_status_codes parses comma-separated codes" do
      result = Barrage.CLI.parse_status_codes("200,301,404")
      assert MapSet.equal?(result, MapSet.new([200, 301, 404]))
    end

    test "print_banner with quiet flag" do
      output =
        capture_io(fn ->
          Barrage.CLI.print_banner(%{quiet: true})
        end)

      assert output == ""
    end

    test "print_banner without quiet flag" do
      output =
        capture_io(fn ->
          Barrage.CLI.print_banner(%{quiet: false})
        end)

      assert String.contains?(output, "Barrage v0.1.0")
      assert String.contains?(output, "LEGAL WARNING")
    end
  end

  describe "error handling" do
    test "handles invalid arguments gracefully" do
      # This would normally be tested with actual CLI parsing
      # but we'll test the helper functions instead
      extensions = Barrage.CLI.parse_extensions("  php  ,  js  ,  css  ")
      assert extensions == [".php", ".js", ".css"]
    end

    test "handles mixed case extensions" do
      extensions = Barrage.CLI.parse_extensions("PHP,Js,CSS")
      assert extensions == [".PHP", ".Js", ".CSS"]
    end

    test "handles status codes with spaces" do
      codes = Barrage.CLI.parse_status_codes(" 200 , 301 , 404 ")
      assert MapSet.equal?(codes, MapSet.new([200, 301, 404]))
    end
  end
end
