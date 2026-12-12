defmodule Kairos.Accounts.Scope do
  @moduledoc """
  Who is making the request. Assigned as `current_scope`, or `nil` when logged out.
  """
  alias Kairos.Accounts.Account

  defstruct account: nil

  def for_account(%Account{} = account), do: %__MODULE__{account: account}
  def for_account(nil), do: nil
end
