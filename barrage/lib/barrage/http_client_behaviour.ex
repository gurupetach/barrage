defmodule Barrage.HttpClientBehaviour do
  @moduledoc """
  Behaviour for HTTP client implementations to enable testing with mocks.
  """

  @callback get(String.t(), map()) :: {:ok, map()} | {:error, any()}
end
