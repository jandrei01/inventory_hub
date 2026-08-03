defmodule InventoryHub.Inventory.Supplier do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "suppliers" do
    field :name, :string
    field :contact_person, :string
    field :email, :string
    field :phone, :string
    field :address, :string

    has_many :products, InventoryHub.Inventory.Product

    timestamps(type: :utc_datetime)
  end

  def changeset(supplier, attrs) do
    supplier
    |> cast(attrs, [:name, :contact_person, :email, :phone, :address])
    |> validate_required([:name])
    |> validate_length(:name, max: 100)
    |> validate_format(:email, ~r/^[^\s]+@[^\s]+$/, message: "must be a valid email")
    |> unique_constraint(:name)
  end
end
