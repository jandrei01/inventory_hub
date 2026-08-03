defmodule InventoryHub.Inventory.StockMovement do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "stock_movements" do
    field :type, :string
    field :quantity, :integer
    field :reference, :string
    field :notes, :string

    belongs_to :product, InventoryHub.Inventory.Product
    belongs_to :user, InventoryHub.Accounts.User

    timestamps(type: :utc_datetime)
  end

  def changeset(stock_movement, attrs) do
    stock_movement
    |> cast(attrs, [:type, :quantity, :reference, :notes, :product_id, :user_id])
    |> validate_required([:type, :quantity, :product_id])
    |> validate_inclusion(:type, ["in", "out"])
    |> validate_number(:quantity, greater_than: 0)
    |> foreign_key_constraint(:product_id)
  end
end
