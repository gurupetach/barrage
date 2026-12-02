defmodule Barrage.Application do
  @moduledoc """
  OTP application entry point.

  Starts an empty supervision tree. Barrage is a CLI, not a long-running
  service: the escript calls `Barrage.CLI.main/1` directly, and the packaged
  release runs the CLI via the `eval` launcher (see `rel/overlays`), which
  starts the application for its dependencies and then invokes the CLI.
  """

  use Application

  @impl true
  def start(_type, _args) do
    Supervisor.start_link([], strategy: :one_for_one, name: Barrage.Supervisor)
  end
end
