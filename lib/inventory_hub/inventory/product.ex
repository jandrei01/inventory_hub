defmodule InventoryHub.Inventory.Product do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "products" do
    field :name, :string
    field :sku, :string
    field :description, :string
    field :unit_price, :decimal
    field :quantity, :integer, default: 0
    field :reorder_level, :integer, default: 10

    belongs_to :category, InventoryHub.Inventory.Category
    belongs_to :supplier, InventoryHub.Inventory.Supplier
    has_many :stock_movements, InventoryHub.Inventory.StockMovement

    timestamps(type: :utc_datetime)
  end

  def changeset(product, attrs) do
    product
    |> cast(attrs, [:name, :sku, :description, :unit_price, :quantity, :reorder_level, :category_id, :supplier_id])
    |> validate_required([:name, :sku, :unit_price])
    |> validate_length(:name, max: 200)
    |> validate_number(:unit_price, greater_than_or_equal_to: 0)
    |> validate_number(:quantity, greater_than_or_equal_to: 0)
    |> validate_number(:reorder_level, greater_than_or_equal_to: 0)
    |> unique_constraint(:sku)
    |> foreign_key_constraint(:category_id)
    |> foreign_key_constraint(:supplier_id)
  end
end
