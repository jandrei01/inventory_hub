defmodule InventoryHub.Inventory do
  import Ecto.Query
  alias InventoryHub.Repo
  alias InventoryHub.Inventory.{Category, Supplier, Product, StockMovement}

  # Categories

  def list_categories(opts \\ []) do
    Category
    |> maybe_search(opts[:search])
    |> order_by([c], asc: c.name)
    |> Repo.all()
  end

  def get_category!(id), do: Repo.get!(Category, id)

  def create_category(attrs) do
    %Category{}
    |> Category.changeset(attrs)
    |> Repo.insert()
  end

  def update_category(%Category{} = category, attrs) do
    category
    |> Category.changeset(attrs)
    |> Repo.update()
  end

  def delete_category(%Category{} = category) do
    category
    |> Ecto.Changeset.change()
    |> Ecto.Changeset.foreign_key_constraint(:products, name: "products_category_id_fkey")
    |> Repo.delete()
  end

  def change_category(%Category{} = category, attrs \\ %{}) do
    Category.changeset(category, attrs)
  end

  # Suppliers

  def list_suppliers(opts \\ []) do
    Supplier
    |> maybe_search(opts[:search])
    |> order_by([s], asc: s.name)
    |> Repo.all()
  end

  def get_supplier!(id), do: Repo.get!(Supplier, id)

  def create_supplier(attrs) do
    %Supplier{}
    |> Supplier.changeset(attrs)
    |> Repo.insert()
  end

  def update_supplier(%Supplier{} = supplier, attrs) do
    supplier
    |> Supplier.changeset(attrs)
    |> Repo.update()
  end

  def delete_supplier(%Supplier{} = supplier) do
    supplier
    |> Ecto.Changeset.change()
    |> Ecto.Changeset.foreign_key_constraint(:products, name: "products_supplier_id_fkey")
    |> Repo.delete()
  end

  def change_supplier(%Supplier{} = supplier, attrs \\ %{}) do
    Supplier.changeset(supplier, attrs)
  end

  # Products

  def list_products(opts \\ []) do
    Product
    |> maybe_search(opts[:search])
    |> maybe_filter_category(opts[:category_id])
    |> maybe_filter_supplier(opts[:supplier_id])
    |> preload([:category, :supplier])
    |> order_by([p], desc: p.inserted_at)
    |> Repo.all()
  end

  def get_product!(id) do
    Product
    |> Repo.get!(id)
    |> Repo.preload([:category, :supplier])
  end

  def create_product(attrs) do
    %Product{}
    |> Product.changeset(attrs)
    |> Repo.insert()
    |> case do
      {:ok, product} -> {:ok, Repo.preload(product, [:category, :supplier])}
      error -> error
    end
  end

  def update_product(%Product{} = product, attrs) do
    product
    |> Product.changeset(attrs)
    |> Repo.update()
    |> case do
      {:ok, product} -> {:ok, Repo.preload(product, [:category, :supplier], force: true)}
      error -> error
    end
  end

  def delete_product(%Product{} = product) do
    Ecto.Multi.new()
    |> Ecto.Multi.delete_all(:stock_movements, from(sm in StockMovement, where: sm.product_id == ^product.id))
    |> Ecto.Multi.delete(:product, product)
    |> Repo.transaction()
    |> case do
      {:ok, %{product: product}} -> {:ok, product}
      {:error, _step, changeset, _changes} -> {:error, changeset}
    end
  end

  def change_product(%Product{} = product, attrs \\ %{}) do
    Product.changeset(product, attrs)
  end

  def low_stock_products do
    Product
    |> where([p], p.quantity <= p.reorder_level)
    |> preload([:category, :supplier])
    |> order_by([p], asc: p.quantity)
    |> Repo.all()
  end

  # Stock Movements

  def stock_in(%Product{} = product, attrs, user) do
    Repo.transaction(fn ->
      movement_attrs =
        Map.merge(attrs, %{"type" => "in", "product_id" => product.id, "user_id" => user.id})

      changeset = StockMovement.changeset(%StockMovement{}, movement_attrs)

      case Repo.insert(changeset) do
        {:ok, movement} ->
          qty = movement.quantity
          {1, _} =
            Product
            |> where([p], p.id == ^product.id)
            |> Repo.update_all(inc: [quantity: qty])

          movement

        {:error, changeset} ->
          Repo.rollback(changeset)
      end
    end)
  end

  def stock_out(%Product{} = product, attrs, user) do
    quantity = attrs["quantity"] || attrs[:quantity] || 0
    quantity = if is_binary(quantity), do: String.to_integer(quantity), else: quantity

    if quantity > product.quantity do
      changeset =
        StockMovement.changeset(%StockMovement{}, attrs)
        |> Ecto.Changeset.add_error(:quantity, "cannot exceed current stock (#{product.quantity})")

      {:error, changeset}
    else
      Repo.transaction(fn ->
        movement_attrs =
          Map.merge(attrs, %{"type" => "out", "product_id" => product.id, "user_id" => user.id})

        changeset = StockMovement.changeset(%StockMovement{}, movement_attrs)

        case Repo.insert(changeset) do
          {:ok, movement} ->
            qty = movement.quantity
            {1, _} =
              Product
              |> where([p], p.id == ^product.id)
              |> Repo.update_all(inc: [quantity: -qty])

            movement

          {:error, changeset} ->
            Repo.rollback(changeset)
        end
      end)
    end
  end

  def list_stock_movements(opts \\ []) do
    StockMovement
    |> maybe_filter_product(opts[:product_id])
    |> maybe_filter_type(opts[:type])
    |> maybe_filter_date_range(opts[:from], opts[:to])
    |> preload([:product, :user])
    |> order_by([m], desc: m.inserted_at)
    |> Repo.all()
  end

  def change_stock_movement(%StockMovement{} = movement, attrs \\ %{}) do
    StockMovement.changeset(movement, attrs)
  end

  # Reports

  def dashboard_stats do
    %{
      total_products: Repo.aggregate(Product, :count),
      total_categories: Repo.aggregate(Category, :count),
      total_suppliers: Repo.aggregate(Supplier, :count),
      low_stock_count: Product |> where([p], p.quantity <= p.reorder_level) |> Repo.aggregate(:count),
      total_value: Repo.one(from p in Product, select: coalesce(sum(p.unit_price * p.quantity), 0))
    }
  end

  def stock_movements_summary(from_date, to_date) do
    from(m in StockMovement,
      where: m.inserted_at >= ^from_date and m.inserted_at <= ^to_date,
      group_by: m.type,
      select: {m.type, sum(m.quantity)}
    )
    |> Repo.all()
    |> Map.new()
  end

  def top_products_by_movement(limit \\ 5) do
    from(m in StockMovement,
      join: p in assoc(m, :product),
      group_by: [p.id, p.name, p.sku],
      select: %{name: p.name, sku: p.sku, total_movements: sum(m.quantity)},
      order_by: [desc: sum(m.quantity)],
      limit: ^limit
    )
    |> Repo.all()
  end

  # Export helpers

  def products_to_csv do
    products = list_products()

    header = "SKU,Name,Category,Supplier,Price,Quantity,Reorder Level\n"

    rows =
      Enum.map_join(products, "\n", fn p ->
        [
          csv_escape(p.sku),
          csv_escape(p.name),
          csv_escape(if(p.category, do: p.category.name, else: "")),
          csv_escape(if(p.supplier, do: p.supplier.name, else: "")),
          Decimal.to_string(p.unit_price),
          to_string(p.quantity),
          to_string(p.reorder_level)
        ]
        |> Enum.join(",")
      end)

    header <> rows
  end

  def stock_movements_to_csv(opts \\ []) do
    movements = list_stock_movements(opts)

    header = "Date,Type,Product,SKU,Quantity,Reference,Notes\n"

    rows =
      Enum.map_join(movements, "\n", fn m ->
        [
          Calendar.strftime(m.inserted_at, "%Y-%m-%d %H:%M"),
          String.upcase(m.type),
          csv_escape(m.product.name),
          csv_escape(m.product.sku),
          to_string(m.quantity),
          csv_escape(m.reference || ""),
          csv_escape(m.notes || "")
        ]
        |> Enum.join(",")
      end)

    header <> rows
  end

  defp csv_escape(nil), do: ""

  defp csv_escape(value) do
    value = to_string(value)
    if String.contains?(value, [",", "\"", "\n"]) do
      "\"#{String.replace(value, "\"", "\"\"")}\""
    else
      value
    end
  end

  # Private filters

  defp maybe_search(query, nil), do: query
  defp maybe_search(query, ""), do: query

  defp maybe_search(query, search) do
    search_term = "%#{search}%"
    where(query, [q], ilike(q.name, ^search_term))
  end

  defp maybe_filter_category(query, nil), do: query
  defp maybe_filter_category(query, ""), do: query
  defp maybe_filter_category(query, id), do: where(query, [p], p.category_id == ^id)

  defp maybe_filter_supplier(query, nil), do: query
  defp maybe_filter_supplier(query, ""), do: query
  defp maybe_filter_supplier(query, id), do: where(query, [p], p.supplier_id == ^id)

  defp maybe_filter_product(query, nil), do: query
  defp maybe_filter_product(query, id), do: where(query, [m], m.product_id == ^id)

  defp maybe_filter_type(query, nil), do: query
  defp maybe_filter_type(query, ""), do: query
  defp maybe_filter_type(query, type), do: where(query, [m], m.type == ^type)

  defp maybe_filter_date_range(query, nil, _), do: query
  defp maybe_filter_date_range(query, _, nil), do: query

  defp maybe_filter_date_range(query, from, to) do
    where(query, [m], m.inserted_at >= ^from and m.inserted_at <= ^to)
  end
end
