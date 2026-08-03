defmodule InventoryHub.Repo.Migrations.CreateCategories do
  use Ecto.Migration

  def change do
    create table(:categories, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :name, :string, null: false
      add :description, :text

      timestamps(type: :utc_datetime)
    end

    create unique_index(:categories, [:name])

    create table(:suppliers, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :name, :string, null: false
      add :contact_person, :string
      add :email, :string
      add :phone, :string
      add :address, :text

      timestamps(type: :utc_datetime)
    end

    create unique_index(:suppliers, [:name])

    create table(:products, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :name, :string, null: false
      add :sku, :string, null: false
      add :description, :text
      add :unit_price, :decimal, precision: 12, scale: 2, null: false
      add :quantity, :integer, null: false, default: 0
      add :reorder_level, :integer, default: 10
      add :category_id, references(:categories, type: :binary_id, on_delete: :nilify_all)
      add :supplier_id, references(:suppliers, type: :binary_id, on_delete: :nilify_all)

      timestamps(type: :utc_datetime)
    end

    create unique_index(:products, [:sku])
    create index(:products, [:category_id])
    create index(:products, [:supplier_id])

    create table(:stock_movements, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :type, :string, null: false
      add :quantity, :integer, null: false
      add :reference, :string
      add :notes, :text
      add :product_id, references(:products, type: :binary_id, on_delete: :restrict), null: false
      add :user_id, references(:users, type: :binary_id, on_delete: :nilify_all)

      timestamps(type: :utc_datetime)
    end

    create index(:stock_movements, [:product_id])
    create index(:stock_movements, [:type])
    create index(:stock_movements, [:inserted_at])
  end
end
