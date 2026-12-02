@echo off
rem Windows launcher for the self-contained Barrage release.
rem Forwards all arguments to the CLI via the release's `eval` command,
rem starting the application (and its deps, e.g. HTTP client) first.
"%~dp0bin\barrage.bat" eval "Application.ensure_all_started(:barrage); Barrage.CLI.main(System.argv())" %*
