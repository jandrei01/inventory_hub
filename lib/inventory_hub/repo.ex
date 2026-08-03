defmodule InventoryHub.Repo do
  use Ecto.Repo,
    otp_app: :inventory_hub,
    adapter: Ecto.Adapters.Postgres
end
